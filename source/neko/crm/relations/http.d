module neko.crm.relations.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.crm.relations.model;
import neko.crm.relations.service;
import neko.crm.application.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(PartnerRelation d){return JSONValue(["partner":JSONValue(d.partner),"target":JSONValue(d.target),"kind":JSONValue(d.kind),"active":JSONValue(d.active),"starts":JSONValue(d.starts),"ends":JSONValue(d.ends),"version":JSONValue(d.revision)]);}
void registerPartnerRelations(URLRouter router,IdentityService iam,AuditService audit,RelationService service){
    audited(router,iam,audit,"GET","/api/v1/partner-relations",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(service is null){send(res,JSONValue(["enabled":JSONValue(false),"items":JSONValue(cast(JSONValue[])[])]));return;}
        auto mode=req.query.get("mode","roles");
        if(mode!="roles"&&mode!="links"){send(res,JSONValue(["error":"invalid_mode"]),422);return;}
        try{JSONValue[] rows;foreach(d;service.list(token(req),req.query.get("partner",""),mode=="links"))rows~=dto(d);send(res,JSONValue(["enabled":JSONValue(true),"items":JSONValue(rows)]));}
        catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
    });
    audited(router,iam,audit,"POST","/api/v1/partner-relations",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        PartnerRelation d;
        try{auto j=requestJson(req);d=PartnerRelation(j["partner"].str,j["target"].str,j["kind"].str,j["active"].get!bool,j["starts"].get!long,j["ends"].get!long,j["version"].get!long);}
        catch(Exception){send(res,JSONValue(["error":"invalid_partner_relation"]),400);return;}
        try{send(res,dto(service.save(token(req),d)),d.revision?200:201);}
        catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
        catch(CustomerConflict){send(res,JSONValue(["error":"version_conflict"]),409);}
        catch(InvalidRelation){send(res,JSONValue(["error":"invalid_partner_relation"]),422);}
    });
}
