module neko.customfields.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.customfields.domain.model;
import neko.customfields.application.service;
import neko.crm.application.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(FieldValue v){return JSONValue(["key":JSONValue(v.key),"kind":JSONValue(v.kind),"value":JSONValue(v.value),"version":JSONValue(v.revision)]);}
void registerFields(URLRouter router,IdentityService iam,AuditService audit,FieldService fields){
    audited(router,iam,audit,"GET","/api/v1/custom-fields",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(fields is null){send(res,JSONValue(["enabled":JSONValue(false)]));return;}
        try {auto p=req.query.get("partner",""); JSONValue[] defs,vals;foreach(d;fields.definitions(token(req),p))defs~=JSONValue(["key":d.key,"kind":d.kind,"de":d.de,"en":d.en]);foreach(v;fields.values(token(req),p))vals~=dto(v);send(res,JSONValue(["enabled":JSONValue(true),"definitions":JSONValue(defs),"values":JSONValue(vals)]));}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
    });
    audited(router,iam,audit,"POST","/api/v1/custom-fields/define",(HTTPServerRequest req, HTTPServerResponse res) {
        auto s=iam.context(token(req));if(!s.user.length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(!iam.isAdmin(token(req))){send(res,JSONValue(["error":"forbidden"]),403);return;}
        if(fields is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        FieldDefinition d;try{auto j=requestJson(req);d=FieldDefinition(j["key"].str,j["kind"].str,j["de"].str,j["en"].str);}catch(Exception){send(res,JSONValue(["error":"invalid_field"]),400);return;}
        try{fields.define(s.tenant,d);send(res,JSONValue(["key":d.key]),201);}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(CustomerConflict){send(res,JSONValue(["error":"version_conflict"]),409);}catch(InvalidField){send(res,JSONValue(["error":"invalid_field"]),422);}
    });
    audited(router,iam,audit,"POST","/api/v1/custom-fields",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(fields is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        string partner;FieldValue v;try{auto j=requestJson(req);partner=j["partner"].str;v=FieldValue(j["key"].str,"",j["value"].str,j["version"].get!long);}catch(Exception){send(res,JSONValue(["error":"invalid_field"]),400);return;}
        try{send(res,dto(fields.save(token(req),partner,v)),v.revision?200:201);}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(CustomerConflict){send(res,JSONValue(["error":"version_conflict"]),409);}catch(InvalidField){send(res,JSONValue(["error":"invalid_field"]),422);}
    });
}
