// SPDX-License-Identifier: Apache-2.0
module neko.crm.marketing.service;

import neko.authorization.application.ports : AuthorizationPort;
import neko.authorization.domain.model : AccessFilter, Resource;
import neko.crm.application.service : CustomerService, CustomerForbidden, CustomerConflict;
import neko.platform.moduleaccess : ModuleAccess;
import std.algorithm : canFind;
import std.datetime.date : Date;
import std.string : strip;
import std.uuid : randomUUID;

struct MarketingEvent {
    string id, organization, title, date;
}

class InvalidEvent : Exception {
    this() { super("invalid_event"); }
}

interface MarketingStore {
    MarketingEvent[] list(string tenant);
    void create(string tenant, MarketingEvent item);
    string[] participants(string tenant, string eventId);
    bool register(string tenant, string eventId, string customer);
}

private void validate(string title, string date) {
    if (!title.strip.length || title.length > 160 || title.canFind('\0') || date.length != 10)
        throw new InvalidEvent;
    try {
        auto day = Date.fromISOExtString(date);
        if (day.year < 1 || day.toISOExtString() != date) throw new InvalidEvent;
    } catch (Exception) { throw new InvalidEvent; }
}

final class MarketingService {
    private MarketingStore store;
    private CustomerService customers;
    private AuthorizationPort access;
    private ModuleAccess modules;

    this(MarketingStore store, CustomerService customers, AuthorizationPort access, ModuleAccess modules) {
        this.store = store;
        this.customers = customers;
        this.access = access;
        this.modules = modules;
    }

    private AccessFilter scopeFor(string token, bool write = false) {
        auto f = access.filter(token, write ? "crm.marketing.manage" : "crm.marketing.read");
        if (!f.granted || !f.tenant.length || !modules.enabled(f.tenant, "crm"))
            throw new CustomerForbidden;
        return f;
    }

    MarketingEvent[] list(string token) {
        auto read = scopeFor(token);
        MarketingEvent[] items;
        foreach (item; store.list(read.tenant))
            if (read.allows(Resource(read.tenant, item.organization))) items ~= item;
        return items;
    }

    string[] writableOrganizations(string token) {
        auto read = scopeFor(token);
        auto write = access.filter(token, "crm.marketing.manage");
        string[] result;
        foreach (org; read.organizations) {
            auto resource = Resource(read.tenant, org);
            if (read.allows(resource) && write.allows(resource)) result ~= org;
        }
        return result;
    }

    MarketingEvent create(string token, string org, string title, string date) {
        auto read = scopeFor(token);
        auto resource = Resource(read.tenant, org);
        if (!read.allows(resource) || !scopeFor(token, true).allows(resource))
            throw new CustomerForbidden;
        validate(title, date);
        auto item = MarketingEvent(randomUUID().toString(), org, title.strip, date);
        store.create(read.tenant, item);
        return item;
    }

    private Resource eventScope(string token, string eventId) {
        auto read = scopeFor(token);
        foreach (item; store.list(read.tenant)) {
            auto resource = Resource(read.tenant, item.organization);
            if (item.id == eventId && read.allows(resource)) return resource;
        }
        throw new CustomerForbidden;
    }

    string[] participants(string token, string eventId) {
        auto resource = eventScope(token, eventId);
        bool[string] visible;
        foreach (customer; customers.list(token))
            if (customer.organization == resource.organization) visible[customer.id] = true;
        string[] ids;
        foreach (id; store.participants(resource.tenant, eventId))
            if (id in visible) ids ~= id;
        return ids;
    }

    void register(string token, string eventId, string customerId) {
        auto resource = eventScope(token, eventId);
        if (!scopeFor(token, true).allows(resource)) throw new CustomerForbidden;
        foreach (customer; customers.list(token)) {
            if (customer.id != customerId || customer.organization != resource.organization) continue;
            if (customer.status != "active" || !["customer","both"].canFind(customer.role))
                throw new InvalidEvent;
            if (!store.register(resource.tenant, eventId, customer.id)) throw new CustomerConflict;
            return;
        }
        throw new CustomerForbidden;
    }
}

unittest {
    import std.exception : assertThrown;
    validate("Workshop", "2028-02-29");
    foreach (day; ["2027-02-29", "2026-04-31", "2026-1-01", "0000-01-01"])
        assertThrown!InvalidEvent(validate("Workshop", day));
    assertThrown!InvalidEvent(validate(" ", "2026-01-01"));
}
