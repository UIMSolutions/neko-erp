module neko.iam.application.service;
import neko.iam.domain.model;
import neko.iam.domain.policy;
import neko.iam.domain.advanced;
import neko.authorization.domain.model;
import neko.iam.application.ports;
import std.algorithm : canFind;
import std.exception : enforce;
import std.datetime : Clock, SysTime;
import core.time : hours, minutes, MonoTime;

struct Session {
    string tenant;
    string user;
    SysTime expires;
    MonoTime lastActivity;
}

final class IdentityService {
    private IdentityStore store;
    private Credentials crypto;
    private Session[string] sessions;
    private string dummy;
    // Single-process session capacity; expired entries are pruned on login.
    private void pruneSessions(SysTime now) {
        foreach (k; sessions.keys)
            if (sessions[k].expires <= now || MonoTime.currTime - sessions[k].lastActivity >= 30
                .minutes)
                sessions.remove(k);
    }

    this(IdentityStore s, Credentials c, string password) {
        store = s;
        crypto = c;
        dummy = c.hash(c.random());
        if (!store.tenants.length)
            createTenant("system", "System", password);
    }

    private void valid(string id) {
        enforce(id.length > 0 && id.length <= 64, "invalid_id");
        foreach (c; id)
            enforce((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_', "invalid_id");
    }

    enum minimumPasswordBytes = 12;
    enum maximumPasswordBytes = 256;

    private void passwordCheck(string p) {
        enforce(p.length >= minimumPasswordBytes && p.length <= maximumPasswordBytes, "invalid_password");
    }

    private string[] adminRights(string t) {
        string[] a;
        foreach (p; permissions)
            if (t == "system" || (p != "tenants.read" && p != "tenants.manage"))
                a ~= p;
        return a;
    }

    void createTenant(string id, string name, string password) {
        valid(id);
        passwordCheck(password);
        enforce(name.length > 0 && name.length <= 200, "invalid_name");
        foreach (t; store.tenants)
            enforce(t.id != id, "tenant_exists");
        store.provision(Tenant(id, name, true), User("admin", ["admin"], crypto.hash(password), true, ""), Role(
                "admin", adminRights(id)));
    }

    Tenant[] tenants() {
        return store.tenants;
    }

    void updateTenant(string id, string name, bool active) {
        enforce(name.length > 0 && name.length <= 200, "invalid_name");
        enforce(id != "system" || active, "protected_system");
        foreach (t; tenants)
            if (t.id == id) {
                store.putTenant(Tenant(id, name, active));
                foreach (k; sessions.keys)
                    if (sessions[k].tenant == id)
                        sessions.remove(k);
                return;
            }
        throw new Exception("unknown_tenant");
    }

    User[] users(string t) {
        return store.users(t);
    }

    Role[] roles(string t) {
        auto rs = store.roles(t);
        foreach (ref r; rs)
            if (r.id == "admin")
                foreach (p; adminRights(t))
                    if (!r.permissions.canFind(p))
                        r.permissions = r.permissions ~ p;
        return rs;
    }

    Organization[] organizations(string t) {
        return store.organizations(t);
    }

    void saveOrganization(string t, Organization o) {
        valid(o.id);
        enforce(o.name.length > 0 && o.name.length <= 200, "invalid_name");
        auto all = organizations(t);
        auto parent = o.parent;
        size_t depth;
        while (parent.length) {
            enforce(parent != o.id && depth++ < all.length, "organization_cycle");
            bool found;
            foreach (x; all)
                if (x.id == parent) {
                    parent = x.parent;
                    found = true;
                    break;
                }
            enforce(found, "unknown_parent");
        }
        store.putOrganization(t, o);
    }

    void addUser(string t, string id, string password, string[] rs, bool active, string org) {
        valid(id);
        enforce(rs.length > 0, "roles_required");
        foreach (r; rs) {
            bool found;
            foreach (x; roles(t))
                if (x.id == r)
                    found = true;
            enforce(found, "unknown_role");
        }
        enforce(id != "admin" || (active && rs.canFind("admin")), "protected_admin");
        if (org.length) {
            bool found;
            foreach (o; organizations(t))
                if (o.id == org && o.active)
                    found = true;
            enforce(found, "unknown_organization");
        }
        string hash;
        foreach (u; users(t))
            if (u.id == id)
                hash = u.hash;
        if (password.length || !hash.length) {
            passwordCheck(password);
            hash = crypto.hash(password);
        }
        store.putUser(t, User(id, rs.dup, hash, active, org));
        foreach (k; sessions.keys)
            if (sessions[k].tenant == t && sessions[k].user == id)
                sessions.remove(k);
    }

    void saveRole(string t, string id, string[] rights, string accessScope = "own") {
        enforce(["own", "subtree", "tenant"].canFind(accessScope), "invalid_scope");
        valid(id);
        enforce(id != "admin", "protected_role");
        foreach (p; rights)
            enforce(adminRights(t).canFind(p) && p != "iam.users.manage" && p != "iam.roles.manage" && p != "organizations.manage" && p != "tenants.manage" && p != "tenants.read", "reserved_or_unknown_permission");
        store.putRole(t, Role(id, rights.dup, accessScope));
    }

    bool activeTenant(string t) {
        foreach (x; tenants)
            if (x.id == t)
                return x.active;
        return false;
    }

    string login(string t, string id, string password) {
        if (password.length > maximumPasswordBytes)
            return "";
        string hash = dummy;
        bool found;
        if (activeTenant(t))
            foreach (u; users(t))
                if (u.id == id && u.active) {
                    hash = u.hash;
                    found = true;
                    break;
                }
        if (!crypto.verify(hash, password) || !found)
            return "";
        auto now = Clock.currTime;
        pruneSessions(now);
        if (sessions.length >= 4096)
            return "";
        auto k = crypto.random();
        sessions[k] = Session(t, id, now + 8.hours, MonoTime.currTime);
        return k;
    }

    Session context(string k, bool touch = true) {
        auto s = k in sessions;
        if (s is null)
            return Session.init;
        if (s.expires <= Clock.currTime || MonoTime.currTime - s.lastActivity >= 30.minutes || !activeTenant(
                s.tenant)) {
            sessions.remove(k);
            return Session.init;
        }
        foreach (u; users(s.tenant))
            if (u.id == s.user && u.active) {
                if (touch)
                    s.lastActivity = MonoTime.currTime;
                return *s;
            }
        sessions.remove(k);
        return Session.init;
    }

    string principal(string k) {
        return context(k).user;
    }

    string tenant(string k) {
        return context(k).tenant;
    }

    string[] rights(string k) {
        auto s = context(k);
        string[] a;
        if (!s.user.length)
            return a;
        foreach (u; users(s.tenant))
            if (u.id == s.user)
                foreach (r; roles(s.tenant))
                    if (u.roles.canFind(r.id))
                        foreach (p; r.permissions)
                            if (!a.canFind(p))
                                a ~= p;
        if (s.user.length)
            foreach (g; store.grants(s.tenant))
                if (g.user == s.user && g.effect == "allow" && current(g, Clock.currTime.toUnixTime()))
                    foreach (r; roles(s.tenant))
                        if (r.id == g.role)
                            foreach (p; r.permissions)
                                if ([
                                        "crm.customers.read",
                                        "crm.customers.create",
                                        "crm.customers.update", "crm.marketing.read", "crm.marketing.manage","sustainability.records.read","sustainability.records.create","education.records.read","education.records.create","fleet.vehicles.read","fleet.vehicles.manage","fleet.service.manage","fleet.plates.manage","fleet.assignments.manage",
                                        "crm.addresses.read",
                                        "crm.addresses.manage",
                                        "crm.contacts.read", "crm.contacts.manage",
                                        "crm.partnerroles.read",
                                        "crm.partnerroles.manage",
                                        "crm.partnerlinks.read",
                                        "crm.partnerlinks.manage",
                                        "crm.finance.bank.read",
                                        "crm.finance.bank.manage",
                                        "crm.finance.tax.read",
                                        "crm.finance.tax.manage",
                                        "crm.finance.terms.read",
                                        "crm.finance.terms.manage",
                                        "crm.customfields.read",
                                        "crm.customfields.manage",
                                        "crm.exchange.import",
                                        "crm.exchange.export", "pim.products.read",
                                        "pim.products.create",
                                        "pim.products.update",
                                        "pim.categories.read",
                                        "pim.categories.manage",
                                        "pim.categories.assign", "pim.units.read",
                                        "pim.variants.read", "pim.variants.manage",
                                        "pim.suppliers.read",
                                        "pim.suppliers.manage", "pim.prices.read",
                                        "pim.prices.manage",
                                        "purchase.requisitions.read",
                                        "purchase.requisitions.create",
                                        "purchase.requisitions.submit",
                                        "purchase.requisitions.approve",
                                        "purchase.requisitions.reject",
                                        "purchase.requisitions.cancel",
                                        "purchase.requisitions.convert",
                                        "purchase.supplierquotes.read",
                                        "purchase.supplierquotes.create",
                                        "purchase.supplierquotes.award",
                                        "purchase.rfqs.read",
                                        "purchase.rfqs.create",
                                        "purchase.receipts.read",
                                        "purchase.receipts.create",
                                        "purchase.receipts.post",
                                        "purchase.receipts.cancel",
                                        "inventory.warehouses.read",
                                        "inventory.warehouses.create",
                                        "inventory.locations.read",
                                        "inventory.locations.create",
                                        "inventory.stock.read",
                                        "inventory.stock.post",
                                        "purchase.reporting.read",
                                        "purchase.orders.read",
                                        "purchase.orders.create",
                                        "purchase.orders.release",
                                        "purchase.orders.cancel",
                                        "sales.reporting.read",
                                        "sales.deliveries.read",
                                        "sales.deliveries.create",
                                        "sales.deliveries.release",
                                        "sales.deliveries.ship",
                                        "sales.deliveries.cancel",
                                        "sales.orders.read", "sales.orders.create",
                                        "sales.orders.release",
                                        "sales.orders.cancel",
                                        "sales.quotations.read",
                                        "sales.quotations.create",
                                        "sales.quotations.release",
                                        "sales.quotations.reject",
                                        "sales.quotations.convert",
                                        "sales.calculation.use", "sales.tax.read",
                                        "sales.tax.manage",
                                        "sales.discounts.apply", "files.hold.manage"
                                    ].canFind(p) && (g.accessScope != "relation" || p == "crm.customers.read") && !a
                                    .canFind(p))
                                    a ~= p;
        if (isAdmin(k) && !a.canFind("audit.events.read"))
            a ~= "audit.events.read";
        return a;
    }

    bool allowed(string k, string p) {
        return rights(k).canFind(p);
    }

    bool isAdmin(string k) {
        auto s = context(k);
        foreach (u; users(s.tenant))
            if (u.id == s.user)
                return u.roles.canFind("admin");
        return false;
    }

    Grant[] grants(string t) {
        return store.grants(t);
    }

    Relationship[] relationships(string t) {
        return store.relationships(t);
    }

    void saveGrant(string t, Grant g) {
        valid(g.id);
        valid(g.user);
        valid(g.role);
        enforce(g.role != "admin" && ["allow", "deny"].canFind(g.effect), "invalid_grant");
        enforce(g.starts >= 0 && g.ends >= 0 && (g.ends == 0 || g.ends > g.starts), "invalid_period");
        bool found;
        foreach (u; users(t))
            if (u.id == g.user)
                found = true;
        enforce(found, "unknown_user");
        found = false;
        foreach (r; roles(t))
            if (r.id == g.role)
                found = true;
        enforce(found, "unknown_role");
        enforce(["own", "subtree", "tenant", "relation"].canFind(g.accessScope), "invalid_scope");
        if (g.accessScope == "relation")
            enforce(["owner", "assignee", "viewer"].canFind(g.organization), "invalid_relation");
        else if (g.accessScope == "tenant")
            enforce(!g.organization.length, "invalid_scope");
        else if (g.organization.length)
            enforce(activePath(g.organization, organizations(t)), "unknown_organization");
        store.putGrant(t, g);
    }

    void saveRelationship(string t, Relationship r) {
        valid(r.id);
        valid(r.user);
        enforce(r.resource.length > 0 && r.resource.length <= 64, "invalid_resource");
        enforce(["owner", "assignee", "viewer"].canFind(r.kind), "invalid_relation");
        bool found;
        foreach (u; users(t))
            if (u.id == r.user)
                found = true;
        enforce(found, "unknown_user");
        store.putRelationship(t, r);
    }

    AccessFilter accessFilter(string k, string permission) {
        auto session = context(k);
        AccessFilter result;
        if (!session.user.length || !permissions.canFind(permission))
            return result;
        result.tenant = session.tenant;
        result.permission = permission;
        result.actor = session.user;
        auto tree = organizations(session.tenant);
        auto rs = roles(session.tenant);
        foreach (u; users(session.tenant))
            if (u.id == session.user) {
                foreach (r; rs)
                    if (u.roles.canFind(r.id) && r.permissions.canFind(permission))
                        result.granted = true;
                if (permits(u, rs, tree, permission, ""))
                    result.organizations ~= "";
                result.activeOrganizations ~= "";
                foreach (o; tree) {
                    if (activePath(o.id, tree))
                        result.activeOrganizations ~= o.id;
                    if (permits(u, rs, tree, permission, o.id))
                        result.organizations ~= o.id;
                }
                if ([
                        "crm.customers.read", "crm.customers.create",
                        "crm.customers.update", "crm.marketing.read", "crm.marketing.manage","sustainability.records.read","sustainability.records.create","education.records.read","education.records.create","fleet.vehicles.read","fleet.vehicles.manage","fleet.service.manage","fleet.plates.manage","fleet.assignments.manage", "crm.addresses.read",
                        "crm.addresses.manage", "crm.contacts.read",
                        "crm.contacts.manage", "crm.partnerroles.read",
                        "crm.partnerroles.manage", "crm.partnerlinks.read",
                        "crm.partnerlinks.manage", "crm.finance.bank.read",
                        "crm.finance.bank.manage", "crm.finance.tax.read",
                        "crm.finance.tax.manage", "crm.finance.terms.read",
                        "crm.finance.terms.manage", "crm.customfields.read",
                        "crm.customfields.manage", "crm.exchange.import",
                        "crm.exchange.export", "pim.products.read",
                        "pim.products.create", "pim.products.update",
                        "pim.categories.read", "pim.categories.manage",
                        "pim.categories.assign", "pim.units.read",
                        "pim.variants.read", "pim.variants.manage",
                        "pim.suppliers.read", "pim.suppliers.manage",
                        "pim.prices.read", "pim.prices.manage",
                        "purchase.requisitions.read",
                        "purchase.requisitions.create",
                        "purchase.requisitions.submit",
                        "purchase.requisitions.approve",
                        "purchase.requisitions.reject",
                        "purchase.requisitions.cancel",
                        "purchase.requisitions.convert",
                        "purchase.supplierquotes.read",
                        "purchase.supplierquotes.create",
                        "purchase.supplierquotes.award", "purchase.rfqs.read",
                        "purchase.rfqs.create", "purchase.receipts.read",
                        "purchase.receipts.create", "purchase.receipts.post",
                        "purchase.receipts.cancel", "inventory.warehouses.read",
                        "inventory.warehouses.create", "inventory.locations.read",
                        "inventory.locations.create", "inventory.stock.read",
                        "inventory.stock.post", "purchase.reporting.read",
                        "purchase.orders.read", "purchase.orders.create",
                        "purchase.orders.release", "purchase.orders.cancel",
                        "sales.reporting.read", "sales.deliveries.read",
                        "sales.deliveries.create", "sales.deliveries.release",
                        "sales.deliveries.ship", "sales.deliveries.cancel",
                        "sales.orders.read", "sales.orders.create",
                        "sales.orders.release", "sales.orders.cancel",
                        "sales.quotations.read", "sales.quotations.create",
                        "sales.quotations.release", "sales.quotations.reject",
                        "sales.quotations.convert", "sales.calculation.use",
                        "sales.tax.read", "sales.tax.manage",
                        "sales.discounts.apply", "files.hold.manage"
                    ].canFind(permission)) {
                    auto now = Clock.currTime.toUnixTime();
                    foreach (g; store.grants(session.tenant))
                        if (g.user == u.id && current(g, now)) {
                            foreach (r; rs)
                                if (r.id == g.role && r.permissions.canFind(permission)) {
                                    if (g.accessScope == "relation") {
                                        if (permission != "crm.customers.read")
                                            continue;
                                        foreach (rel; store.relationships(session.tenant))
                                            if (relationMatches(g, rel, u.id, rel.resource)) {
                                                if (g.effect == "deny")
                                                    result.deniedIds ~= rel.resource;
                                                else if (g.effect == "allow") {
                                                    result.relatedIds ~= rel.resource;
                                                    result.granted = true;
                                                }
                                            }
                                    } else
                                        foreach (org; result.activeOrganizations)
                                            if (scoped(g, u, org, tree)) {
                                                if (g.effect == "deny")
                                                    result.deniedOrganizations ~= org;
                                                else if (g.effect == "allow") {
                                                    if (!result.organizations.canFind(org))
                                                        result.organizations ~= org;
                                                    result.granted = true;
                                                }
                                            }
                                }
                        }
                }
                return result;
            }
        return result;
    }

    string organization(string k) {
        auto s = context(k);
        foreach (u; users(s.tenant))
            if (u.id == s.user)
                return u.organization;
        return "";
    }

    // Derive both owner dimensions from a live session. Never refresh peers.
    private bool otherSessions(string current, bool revoke, out size_t count) {
        auto owner = context(current);
        if (!owner.user.length)
            return false;
        pruneSessions(Clock.currTime);
        if (current !in sessions)
            return false;
        foreach (key; sessions.keys) {
            auto peer = sessions[key];
            if (key == current || peer.tenant != owner.tenant || peer.user != owner.user)
                continue;
            ++count;
            if (revoke)
                sessions.remove(key);
        }
        return true;
    }

    bool countOtherSessions(string current, out size_t count) {
        return otherSessions(current, false, count);
    }

    bool revokeOtherSessions(string current, out size_t count) {
        return otherSessions(current, true, count);
    }

    void logout(string k) {
        sessions.remove(k);
    }
}
