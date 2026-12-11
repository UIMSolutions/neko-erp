module neko.iam.domain.policy;
import neko.iam.domain.model;
import std.algorithm : canFind;

// A missing, disabled or cyclic ancestor makes an organization unusable.
bool activePath(string id, Organization[] tree) {
    if (!id.length) return false;
    size_t steps;
    while (id.length) {
        if (++steps > tree.length) return false;
        bool found;
        foreach (o; tree) if (o.id == id) {
            if (!o.active) return false;
            id = o.parent; found = true; break;
        }
        if (!found) return false;
    }
    return true;
}
bool matchesScope(string accessScope, string subject, string resource, Organization[] tree) {
    // Unassigned records are visible only to tenant-wide roles.
    if (resource.length && !activePath(resource, tree)) return false;
    if (accessScope == "tenant") return true;
    if (!activePath(subject, tree) || !resource.length) return false;
    if (accessScope == "own") return subject == resource;
    if (accessScope != "subtree") return false;
    while (resource.length) {
        if (resource == subject) return true;
        foreach (o; tree) if (o.id == resource) { resource = o.parent; break; }
    }
    return false;
}
bool permits(User user, Role[] roles, Organization[] tree, string permission, string resource) {
    if (!user.active) return false;
    foreach (r; roles) if (user.roles.canFind(r.id) && r.permissions.canFind(permission)) {
        if (matchesScope(r.id == "admin" ? "tenant" : r.accessScope, user.organization, resource, tree)) return true;
    }
    return false;
}
unittest {
    auto tree = [Organization("root","Root","",true), Organization("a","A","root",true), Organization("b","B","root",true)];
    assert(matchesScope("subtree","root","a",tree));
    assert(!matchesScope("subtree","a","b",tree));
    assert(!matchesScope("own","root","a",tree));
    assert(!matchesScope("own","","",tree));
    assert(matchesScope("tenant","","",tree));
    auto u = User("u",["r","w"],"",true,"a");
    auto roles = [Role("r",["read"],"tenant"), Role("w",["write"],"own")];
    assert(permits(u,roles,tree,"read","b"));
    assert(!permits(u,roles,tree,"write","b"));
    tree[0].active = false;
    assert(!permits(u,roles,tree,"read","a"));
}
