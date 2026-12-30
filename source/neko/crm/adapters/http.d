module neko.crm.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.platform.adapters.securityheaders;
import neko.audit.application.service : AuditService;
import neko.audit.adapters.http : audited;
import neko.iam.application.service;
import neko.iam.domain.advanced;
import neko.iam.adapters.http : send;
import neko.authorization.domain.model;
import neko.iam.adapters.http : guard, token;
import neko.crm.application.service;
import neko.crm.domain.customer;
import neko.platform.modules;
import neko.platform.moduleaccess;
import neko.events.application.ports;
import std.json : JSONValue;
private JSONValue dto(Customer c) {
    return JSONValue(["id":JSONValue(c.id),"name":JSONValue(c.name),"organization":JSONValue(c.organization),"kind":JSONValue(c.kind),"role":JSONValue(c.role),"version":JSONValue(c.revision),"number":JSONValue(c.number),"status":JSONValue(c.status)]);
}
void registerHttp(URLRouter router, CustomerService service, ModuleRegistry registry, IdentityService iam, AuditService audit, ModuleAccess modules, EventDispatcher events) {

    auto shell = (HTTPServerRequest req, HTTPServerResponse res) {
        securityHeaders(res);
        res.writeBody(import("index.html"), "text/html; charset=utf-8");
    };
    router.get("/", shell);
    foreach (slug; ["sustainability", "educations", "automotive", "marketing", "pim", "inventories", "scm", "commerce", "retail", "operations", "hcm", "timesheet"]) {
        router.get("/apps/" ~ slug, shell);
        router.get("/apps/" ~ slug ~ "/", shell);
    }
    router.get("/assets/app.js", (HTTPServerRequest req, HTTPServerResponse res) { securityHeaders(res); res.writeBody(import("app.js"), "application/javascript; charset=utf-8"); });
    router.get("/health", (HTTPServerRequest req, HTTPServerResponse res) { securityHeaders(res); res.writeBody(`{"status":"ok"}`, "application/json"); });
    audited(router,iam,audit,"GET","/api/v1/modules", (HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"modules.read"))return;
        JSONValue[] result;
        foreach (m; registry.list()) result ~= JSONValue(["id":JSONValue(m.id),"title":JSONValue(m.title),"dependencies":JSONValue(m.dependencies),"enabled":JSONValue(modules.enabled(iam.tenant(token(req)),m.id)),"configurable":JSONValue(events !is null && (m.id=="crm" || m.id=="fleet" || m.id=="education" || m.id=="sustainability"))]);
        res.writeBody(JSONValue(result).toString(), "application/json");
    });
    audited(router,iam,audit,"POST","/api/v1/modules", (HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"modules.read"))return;
        auto k=token(req);
        if(!iam.isAdmin(k)){send(res,JSONValue(["error":"forbidden"]),403);return;}
        if(events is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        try { modules.setEnabled(iam.tenant(k),requestJson(req)["id"].str,requestJson(req)["enabled"].get!bool); }
        catch(Exception){send(res,JSONValue(["error":"module_change_failed"]),422);return;}
        send(res,JSONValue(["status":"ok"]));
    });
    audited(router,iam,audit,"POST","/api/v1/events/dispatch", (HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"modules.read"))return;
        auto k=token(req);
        if(!iam.isAdmin(k)){send(res,JSONValue(["error":"forbidden"]),403);return;}
        if(events is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        send(res,JSONValue(["processed":JSONValue(events.dispatchOne(iam.tenant(k)))]));
    });
    audited(router,iam,audit,"GET","/api/v1/events/failed",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"modules.read"))return;
        auto k=token(req);
        if(!iam.isAdmin(k)){send(res,JSONValue(["error":"forbidden"]),403);return;}
        if(events is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        JSONValue[] rows;
        foreach(e;events.failed(iam.tenant(k))) rows~=JSONValue(["id":JSONValue(e.id),"eventType":JSONValue(e.eventType),"attempts":JSONValue(e.attempts)]);
        send(res,JSONValue(rows));
    });
    audited(router,iam,audit,"POST","/api/v1/events/retry",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"modules.read"))return;
        auto k=token(req);
        if(!iam.isAdmin(k)){send(res,JSONValue(["error":"forbidden"]),403);return;}
        if(events is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        string id;
        try {id=requestJson(req)["id"].str;if(!id.length||id.length>64)throw new Exception("invalid_id");}
        catch(Exception){send(res,JSONValue(["error":"invalid_id"]),400);return;}
        if(!events.retry(iam.tenant(k),id)){send(res,JSONValue(["error":"not_found"]),404);return;}
        send(res,JSONValue(["status":"ok"]));
    });
    audited(router,iam,audit,"GET","/api/v1/customer-organizations", (HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"crm.customers.create"))return;
        auto k=token(req); if(!modules.enabled(iam.tenant(k),"crm")){send(res,JSONValue(["error":"module_disabled"]),403);return;} JSONValue[] result;
        auto filter=iam.accessFilter(k,"crm.customers.create");
        if(filter.allows(Resource(filter.tenant,""))) result ~= JSONValue(["id":"","name":"—"]);
        foreach(o;iam.organizations(iam.tenant(k)))
            if(filter.allows(Resource(filter.tenant,o.id))) result ~= JSONValue(["id":o.id,"name":o.name]);
        res.headers["Cache-Control"]="no-store";
        res.writeBody(JSONValue(result).toString(),"application/json");
    });
    audited(router,iam,audit,"POST","/api/v1/relationships", (HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"iam.roles.manage"))return;
        try { auto j=requestJson(req); auto k=token(req); auto id=j["resource"].str;
            bool found; foreach(c;service.list(k)) if(c.id==id) found=true;
            if(!found){send(res,JSONValue(["error":"unknown_resource"]),422);return;}
            iam.saveRelationship(iam.tenant(k),Relationship(j["id"].str,j["user"].str,id,j["kind"].str,j["active"].get!bool));
            send(res,JSONValue(["status":"ok"]));
        }catch(Exception){send(res,JSONValue(["error":"invalid_relationship"]),422);}
    });
    audited(router,iam,audit,"GET","/api/v1/customers", (HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"crm.customers.read"))return;
        res.headers["Cache-Control"]="no-store";
        JSONValue[] result;
        if(!modules.enabled(iam.tenant(token(req)),"crm")){send(res,JSONValue(["error":"module_disabled"]),403);return;}
        foreach (c; service.list(token(req))) result ~= dto(c);
        res.writeBody(JSONValue(result).toString(), "application/json");
    });
    audited(router,iam,audit,"POST","/api/v1/customers/update",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"crm.customers.update"))return;
        string id,name,kind,role,status; long revision;
        try { auto j=requestJson(req); id=j["id"].str; name=j["name"].str; kind=j["kind"].str; role=j["role"].str; revision=j["version"].get!long; if("status" in j) status=j["status"].str; }
        catch(Exception){send(res,JSONValue(["error":"invalid_partner"]),400);return;}
        try { send(res,dto(service.update(token(req),id,name,kind,role,revision,res.headers.get("X-Request-ID",""),status))); }
        catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
        catch(CustomerConflict){send(res,JSONValue(["error":"version_conflict"]),409);}
        catch(InvalidCustomer){send(res,JSONValue(["error":"invalid_partner"]),422);}
    });
    audited(router,iam,audit,"POST","/api/v1/customers", (HTTPServerRequest req, HTTPServerResponse res) {
        if(!guard(req,res,iam,"crm.customers.create"))return;
        string name, organization, kind="organization", role="customer";
        try { name = requestJson(req)["name"].get!string; organization = requestJson(req)["organization"].get!string; auto j=requestJson(req); if("kind" in j) kind=j["kind"].str; if("role" in j) role=j["role"].str; }
        catch (Exception e) {
            res.statusCode = 400;
            res.writeBody(`{"error":"Expected JSON name"}`, "application/json"); return;
        }
        Customer customer;
        try { customer = service.create(token(req), name, organization, res.headers.get("X-Request-ID", ""),kind,role); }
        catch (CustomerForbidden e) { res.statusCode=403; res.writeBody(`{"error":"forbidden"}`, "application/json"); return; }
        catch (InvalidCustomer e) {
            res.statusCode = 422;
            res.writeBody(JSONValue(["error":e.msg]).toString(), "application/json"); return;
        }
        res.statusCode = 201;
        res.writeBody(dto(customer).toString(), "application/json");
    });
}
