module neko.iam.domain.advanced;
import neko.iam.domain.model;
import neko.iam.domain.policy : matchesScope, activePath;
import std.algorithm : canFind;
struct Grant {
    string id, user, role, accessScope, organization, effect;
    long starts, ends;
}
struct Relationship {
    string id, user, resource, kind;
    bool active;
}
bool current(Grant g, long now) { return g.starts <= now && (g.ends == 0 || now < g.ends); }
bool scoped(Grant g, User u, string org, Organization[] tree) {
    return matchesScope(g.accessScope, g.organization.length ? g.organization : u.organization, org, tree);
}
bool relationMatches(Grant g, Relationship r, string user, string resource) {
    return g.accessScope == "relation" && r.active && r.user == user && r.resource == resource && r.kind == g.organization;
}
unittest {
    auto g=Grant("g","u","reader","relation","assignee","allow",10,20);
    assert(!current(g,9)); assert(current(g,10)); assert(!current(g,20));
    assert(relationMatches(g,Relationship("x","u","c","assignee",true),"u","c"));
    assert(!relationMatches(g,Relationship("x","v","c","assignee",true),"u","c"));
}
