module neko.authorization.domain.model;
import std.algorithm : canFind;
struct Resource { string tenant; string organization; string id; }
struct Decision { bool allowed; string reason; }
// A request-local, action-specific allowlist. Empty organization is an explicit grant.
struct AccessFilter {
    string tenant;
    string permission;
    bool granted;
    string[] organizations;
    string[] relatedIds;
    string[] deniedIds;
    string[] deniedOrganizations;
    string[] activeOrganizations;
    string actor;
    bool allows(Resource resource) const {
        return granted && tenant.length != 0 && resource.tenant == tenant && !deniedOrganizations.canFind(resource.organization)
            && (!resource.id.length || !deniedIds.canFind(resource.id))
            && (organizations.canFind(resource.organization) ||
                (resource.id.length && activeOrganizations.canFind(resource.organization) && relatedIds.canFind(resource.id)));
    }
    Decision decide(Resource resource) const {
        if (!tenant.length || resource.tenant != tenant) return Decision(false,"tenant_mismatch");
        if (!granted) return Decision(false,"missing_permission");
        if (!allows(resource)) return Decision(false,"outside_scope");
        return Decision(true,"permit");
    }
}
unittest {
    auto f = AccessFilter("a","crm.customers.read",true,["sales"]);
    assert(f.allows(Resource("a","sales")));
    assert(!f.allows(Resource("b","sales")));
    assert(!f.allows(Resource("a","")));
    assert(!AccessFilter.init.allows(Resource.init));
}
unittest {
    auto f = AccessFilter("a","crm.customers.read",true,["sales"]);
    f.activeOrganizations=["sales","finance"];
    f.relatedIds=["c1"];
    assert(f.allows(Resource("a","finance","c1")));
    assert(!f.allows(Resource("b","finance","c1")));
    assert(!f.allows(Resource("a","inactive","c1")));
    f.deniedIds=["c1"];
    assert(!f.allows(Resource("a","finance","c1")));
    assert(!f.allows(Resource("a","sales","c1")));
    f.deniedOrganizations=["sales"];
    assert(!f.allows(Resource("a","sales","c2")));
}
