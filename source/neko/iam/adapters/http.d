module neko.iam.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.iam.application.ratelimit;
import core.time : MonoTime;
import neko.audit.application.service : AuditService;
import neko.audit.adapters.http : audited;
import neko.iam.application.service;
import neko.iam.domain.model;
import neko.iam.domain.advanced;
import std.json : JSONValue;
import std.algorithm : startsWith;
string token(HTTPServerRequest req){auto h=req.headers.get("Authorization", ""); return h.startsWith("Bearer ") ? h[7..$] : "";}
void send(HTTPServerResponse res,JSONValue body,int status=200){res.statusCode=status;res.headers["Cache-Control"]="no-store";res.writeBody(body.toString(),"application/json");}
bool guard(HTTPServerRequest req,HTTPServerResponse res,IdentityService iam,string permission){
    if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return false;}
    if(!iam.allowed(token(req),permission) || ((permission=="iam.users.manage" || permission=="iam.roles.manage" || permission=="organizations.manage") && !iam.isAdmin(token(req)))){send(res,JSONValue(["error":"forbidden"]),403);return false;}return true;
}
private string[] strings(JSONValue j){string[] a;foreach(x;j.array)a~=x.get!string;return a;}
unittest {
    import std.json : parseJSON;
    import std.exception : assertThrown;
    assert(strings(parseJSON(`["admin","reader"]`)) == ["admin","reader"]);
    assert(strings(parseJSON(`[]`)).length == 0);
    assertThrown(strings(parseJSON(`{"role":"admin"}`)));
    assertThrown(strings(parseJSON(`[1]`)));
}
void registerIAM(URLRouter router,IdentityService iam,AuditService audit){
 auto limiter=new LoginLimiter;
 auto started=MonoTime.currTime;
 audited(router,iam,audit,"POST","/api/v1/login",(HTTPServerRequest req, HTTPServerResponse res) {try{auto tenant=requestJson(req)["tenant"].get!string; auto user=requestJson(req)["user"].get!string; if(!limiter.admit(tenant,user,(MonoTime.currTime-started).total!"seconds")){res.headers["Retry-After"]="60";send(res,JSONValue(["error":"rate_limited"]),429);return;} auto t=iam.login(tenant,user,requestJson(req)["password"].get!string);if(!t.length){send(res,JSONValue(["error":"invalid_login"]),401);return;}try { audit.record(iam.tenant(t),iam.principal(t),"login.success","result","200",res.headers.get("X-Request-ID","login")); } catch(Exception) { iam.logout(t);send(res,JSONValue(["error":"audit_unavailable"]),503);return; }send(res,JSONValue(["token":t]));}catch(Exception){send(res,JSONValue(["error":"invalid_login"]),400);}});
 audited(router,iam,audit,"POST","/api/v1/logout",(HTTPServerRequest req, HTTPServerResponse res) {iam.logout(token(req));send(res,JSONValue(["status":"ok"]));});
 audited(router, iam, audit, "GET", "/api/v1/me/security",
     (HTTPServerRequest req, HTTPServerResponse res) {
         size_t count;
         if (!iam.countOtherSessions(token(req), count)) {
             send(res, JSONValue(["error":"unauthorized"]), 401);
             return;
         }
         send(res, JSONValue([
             "otherSessions": JSONValue(count),
             "minimumPasswordBytes": JSONValue(IdentityService.minimumPasswordBytes),
             "maximumPasswordBytes": JSONValue(IdentityService.maximumPasswordBytes)
         ]));
     });
 audited(router, iam, audit, "POST", "/api/v1/me/sessions/revoke-others",
     (HTTPServerRequest req, HTTPServerResponse res) {
         size_t count;
         if (!iam.revokeOtherSessions(token(req), count)) {
             send(res, JSONValue(["error":"unauthorized"]), 401);
             return;
         }
         send(res, JSONValue(["revoked":JSONValue(count)]));
     });
 audited(router,iam,audit,"GET","/api/v1/me",(HTTPServerRequest req, HTTPServerResponse res) {auto t=token(req);auto id=iam.principal(t);if(!id.length){send(res,JSONValue(["error":"unauthorized"]),401);return;}send(res,JSONValue(["user":JSONValue(id),"tenant":JSONValue(iam.tenant(t)),"organization":JSONValue(iam.organization(t)),"permissions":JSONValue(iam.rights(t)),"isAdmin":JSONValue(iam.isAdmin(t))]));});
 audited(router,iam,audit,"GET","/api/v1/grants",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.roles.manage"))return; JSONValue[] a;foreach(g;iam.grants(iam.tenant(token(req))))a~=JSONValue(["id":JSONValue(g.id),"user":JSONValue(g.user),"role":JSONValue(g.role),"scope":JSONValue(g.accessScope),"organization":JSONValue(g.organization),"effect":JSONValue(g.effect),"starts":JSONValue(g.starts),"ends":JSONValue(g.ends)]);send(res,JSONValue(a));});
 audited(router,iam,audit,"POST","/api/v1/grants",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.roles.manage"))return;try{auto j=requestJson(req);iam.saveGrant(iam.tenant(token(req)),Grant(j["id"].str,j["user"].str,j["role"].str,j["scope"].str,j["organization"].str,j["effect"].str,j["starts"].integer,j["ends"].integer));send(res,JSONValue(["status":"ok"]));}catch(Exception){send(res,JSONValue(["error":"invalid_grant"]),422);}});
 audited(router,iam,audit,"GET","/api/v1/relationships",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.roles.manage"))return;JSONValue[] a;foreach(r;iam.relationships(iam.tenant(token(req))))a~=JSONValue(["id":JSONValue(r.id),"user":JSONValue(r.user),"resource":JSONValue(r.resource),"kind":JSONValue(r.kind),"active":JSONValue(r.active)]);send(res,JSONValue(a));});
 audited(router,iam,audit,"GET","/api/v1/users",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.users.read"))return;JSONValue[] a;foreach(u;iam.users(iam.tenant(token(req))))a~=JSONValue(["id":JSONValue(u.id),"roles":JSONValue(u.roles),"active":JSONValue(u.active),"organization":JSONValue(u.organization)]);send(res,JSONValue(a));});
 audited(router,iam,audit,"POST","/api/v1/users",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.users.manage"))return;try{auto j=requestJson(req);iam.addUser(iam.tenant(token(req)),j["id"].get!string,j["password"].get!string,strings(j["roles"]),j["active"].get!bool,j["organization"].get!string);send(res,JSONValue(["status":"ok"]));}catch(Exception){send(res,JSONValue(["error":"invalid_user"]),422);}});
 audited(router,iam,audit,"GET","/api/v1/roles",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.roles.read"))return;JSONValue[] a;foreach(r;iam.roles(iam.tenant(token(req))))a~=JSONValue(["id":JSONValue(r.id),"permissions":JSONValue(r.permissions),"scope":JSONValue(r.id=="admin"?"tenant":r.accessScope)]);send(res,JSONValue(a));});
 audited(router,iam,audit,"POST","/api/v1/roles",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.roles.manage"))return;try{iam.saveRole(iam.tenant(token(req)),requestJson(req)["id"].get!string,strings(requestJson(req)["permissions"]),requestJson(req)["scope"].get!string);send(res,JSONValue(["status":"ok"]));}catch(Exception){send(res,JSONValue(["error":"invalid_role"]),422);}});
 audited(router,iam,audit,"GET","/api/v1/permissions",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"iam.permissions.read"))return;string[] a;foreach(p;permissions)if(iam.tenant(token(req))=="system"||(p!="tenants.read"&&p!="tenants.manage"))a~=p;send(res,JSONValue(a));});
 audited(router,iam,audit,"GET","/api/v1/tenants",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"tenants.read"))return;JSONValue[] a;foreach(t;iam.tenants)a~=JSONValue(["id":JSONValue(t.id),"name":JSONValue(t.name),"active":JSONValue(t.active)]);send(res,JSONValue(a));});
 audited(router,iam,audit,"POST","/api/v1/tenants",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"tenants.manage"))return;try{auto j=requestJson(req); if(j["create"].get!bool)iam.createTenant(j["id"].get!string,j["name"].get!string,j["password"].get!string);else iam.updateTenant(j["id"].get!string,j["name"].get!string,j["active"].get!bool);send(res,JSONValue(["status":"ok"]));}catch(Exception){send(res,JSONValue(["error":"invalid_tenant"]),422);}});
 audited(router,iam,audit,"GET","/api/v1/organizations",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"organizations.read"))return;JSONValue[] a;foreach(o;iam.organizations(iam.tenant(token(req))))a~=JSONValue(["id":JSONValue(o.id),"name":JSONValue(o.name),"parent":JSONValue(o.parent),"active":JSONValue(o.active)]);send(res,JSONValue(a));});
 audited(router,iam,audit,"POST","/api/v1/organizations",(HTTPServerRequest req, HTTPServerResponse res) {if(!guard(req,res,iam,"organizations.manage"))return;try{auto j=requestJson(req);iam.saveOrganization(iam.tenant(token(req)),Organization(j["id"].get!string,j["name"].get!string,j["parent"].get!string,j["active"].get!bool));send(res,JSONValue(["status":"ok"]));}catch(Exception){send(res,JSONValue(["error":"invalid_organization"]),422);}});
}
