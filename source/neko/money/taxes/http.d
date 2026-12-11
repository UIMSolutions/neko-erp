module neko.money.taxes.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.money.taxes.model;
import neko.money.taxes.service;
import neko.sales.domain.model : OrderForbidden;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(TaxRate r){return JSONValue(["code":JSONValue(r.code),"starts":JSONValue(r.starts),"bps":JSONValue(r.bps)]);}
void registerTaxes(URLRouter router,IdentityService iam,AuditService audit,TaxService service){
 audited(router,iam,audit,"GET","/api/v1/tax-rates",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(r;service.list(k))rows~=dto(r);send(res,JSONValue(rows));}catch(OrderForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/tax-rates",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}TaxRate r;try{auto j=requestJson(req);r=TaxRate(j["code"].str,j["starts"].integer,j["bps"].integer);}catch(Exception){send(res,JSONValue(["error":"invalid_tax"]),400);return;}try{service.create(k,r);send(res,dto(r),201);}catch(OrderForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(InvalidTax){send(res,JSONValue(["error":"invalid_tax"]),422);}});
}
