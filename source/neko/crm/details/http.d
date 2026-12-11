module neko.crm.details.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.crm.details.model;
import neko.crm.details.service;
import neko.crm.application.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(PartnerDetail d){return JSONValue(["id":JSONValue(d.id),"partner":JSONValue(d.partner),"kind":JSONValue(d.kind),"category":JSONValue(d.category),"name":JSONValue(d.name),"street":JSONValue(d.street),"postal":JSONValue(d.postal),"city":JSONValue(d.city),"country":JSONValue(d.country),"email":JSONValue(d.email),"phone":JSONValue(d.phone),"channel":JSONValue(d.channel),"version":JSONValue(d.revision)]);}
void registerDetails(URLRouter router,IdentityService iam,AuditService audit,DetailService service){
    audited(router,iam,audit,"GET","/api/v1/partner-details",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(service is null){send(res,JSONValue(["enabled":JSONValue(false),"items":JSONValue(cast(JSONValue[])[])]));return;}
        try {JSONValue[] rows;foreach(d;service.list(token(req),req.query.get("partner",""),req.query.get("kind",""))) rows~=dto(d);send(res,JSONValue(["enabled":JSONValue(true),"items":JSONValue(rows)]));}
        catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
        catch(InvalidDetail){send(res,JSONValue(["error":"invalid_detail"]),422);}
    });
    audited(router,iam,audit,"POST","/api/v1/partner-details",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        PartnerDetail d;
        try {auto j=requestJson(req); d=PartnerDetail(j["id"].str,j["partner"].str,j["kind"].str,j["category"].str,j["name"].str,j["street"].str,j["postal"].str,j["city"].str,j["country"].str,j["email"].str,j["phone"].str,j["channel"].str,j["version"].get!long);}
        catch(Exception){send(res,JSONValue(["error":"invalid_detail"]),400);return;}
        try {send(res,dto(service.save(token(req),d)),d.id.length?200:201);}
        catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
        catch(CustomerConflict){send(res,JSONValue(["error":"version_conflict"]),409);}
        catch(InvalidDetail){send(res,JSONValue(["error":"invalid_detail"]),422);}
    });
}
