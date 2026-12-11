module neko.platform.adapters.contributionhttp;
import vibe.vibe;
import neko.platform.contributions;
import neko.platform.moduleaccess;
import neko.iam.application.service;
import neko.iam.adapters.http : token, send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import neko.crm.application.service;
import neko.pim.application.service : ProductService, ProductForbidden;
import std.json : JSONValue;
import std.string : toLower, strip;
import std.algorithm : canFind;
void registerContributions(URLRouter router, ContributionCatalog catalog, IdentityService iam, AuditService audit, ModuleAccess modules, CustomerService customers, ProductService products = null) {
    Contribution[] visible(string k) {
        Contribution[] result;
        auto tenant=iam.tenant(k);
        if(!tenant.length) return result;
        foreach(c;catalog.list) {
            if(!modules.enabled(tenant,c.moduleId)) continue;
            if(c.permission.length && !iam.allowed(k,c.permission)) continue;
            if(c.permission=="iam.roles.manage" && !iam.isAdmin(k)) continue;
            result~=c;
        }
        return result;
    }
    audited(router,iam,audit,"GET","/api/v1/contributions",(HTTPServerRequest req, HTTPServerResponse res) {
        auto k=token(req);
        if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        JSONValue[] rows;
        foreach(c;visible(k)) rows~=JSONValue(["page":c.page,"permission":c.permission,"de":c.de,"en":c.en,"helpDe":c.helpDe,"helpEn":c.helpEn]);
        send(res,JSONValue(rows));
    });
    audited(router,iam,audit,"GET","/api/v1/search",(HTTPServerRequest req, HTTPServerResponse res) {
        auto k=token(req);
        if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        auto q=req.query.get("q", "");
        if(q.length>128){send(res,JSONValue(["error":"query_too_long"]),400);return;}
        q=q.strip.toLower;
        bool de=req.query.get("lang","de")!="en";
        JSONValue[] rows;
        bool crm,pim;
        foreach(c;visible(k)) {
            auto title=de?c.de:c.en;
            if(c.page=="customers") crm=true;
            if(c.page=="products") pim=true;
            if(title.toLower.canFind(q) || (de?c.helpDe:c.helpEn).toLower.canFind(q)) rows~=JSONValue(["title":title,"page":c.page]);
        }
        if(crm && q.length) {
            foreach(c;customers.list(k)) {
                if(rows.length>=50) break;
                if((c.name~" "~c.id~" "~c.number).toLower.canFind(q)) rows~=JSONValue(["title":c.name,"page":"customers"]);
            }
        }
        if(pim && products !is null && q.length) {
            try { foreach(p;products.list(k)) {
                if(rows.length>=50) break;
                if((p.name~" "~p.number~" "~p.id).toLower.canFind(q)) rows~=JSONValue(["title":p.number~" "~p.name,"page":"products"]);
            }} catch(ProductForbidden) {}
        }
        send(res,JSONValue(rows));
    });
}
