module neko.crm.finance.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.crm.finance.model;
import neko.crm.finance.service;
import neko.crm.application.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(FinancialDetail d){return JSONValue(["id":JSONValue(d.id),"partner":JSONValue(d.partner),"kind":JSONValue(d.kind),"label":JSONValue(d.label),"value":JSONValue(d.value),"bic":JSONValue(d.bic),"netDays":JSONValue(d.netDays),"discountDays":JSONValue(d.discountDays),"discountBps":JSONValue(d.discountBps),"version":JSONValue(d.revision)]);}
void registerFinance(URLRouter router,IdentityService iam,AuditService audit,FinanceService service){
    audited(router,iam,audit,"GET","/api/v1/partner-finance",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(service is null){send(res,JSONValue(["enabled":JSONValue(false),"items":JSONValue(cast(JSONValue[])[])]));return;}
        try {JSONValue[] rows;foreach(d;service.list(token(req),req.query.get("partner",""),req.query.get("kind",""))) rows~=dto(d);send(res,JSONValue(["enabled":JSONValue(true),"items":JSONValue(rows)]));}
        catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
        catch(InvalidFinance){send(res,JSONValue(["error":"invalid_finance"]),422);}
    });
    audited(router,iam,audit,"POST","/api/v1/partner-finance",(HTTPServerRequest req, HTTPServerResponse res) {
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        FinancialDetail d;
        try {auto j=requestJson(req); d=FinancialDetail(j["id"].str,j["partner"].str,j["kind"].str,j["label"].str,j["value"].str,j["bic"].str,j["netDays"].get!long,j["discountDays"].get!long,j["discountBps"].get!long,j["version"].get!long);}
        catch(Exception){send(res,JSONValue(["error":"invalid_finance"]),400);return;}
        try {send(res,dto(service.save(token(req),d,iam.principal(token(req)),res.headers.get("X-Request-ID",""))),d.revision?200:201);}
        catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
        catch(CustomerConflict){send(res,JSONValue(["error":"version_conflict"]),409);}
        catch(InvalidFinance){send(res,JSONValue(["error":"invalid_finance"]),422);}
    });
}
