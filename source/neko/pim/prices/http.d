module neko.pim.prices.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.pim.prices.model;
import neko.pim.prices.service;
import neko.pim.application.service : ProductForbidden,ProductConflict;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(Price v){return JSONValue(["id":JSONValue(v.id),"product":JSONValue(v.product),"kind":JSONValue(v.kind),"currency":JSONValue(v.currency),"amountMinor":JSONValue(v.amountMinor),"minimum":JSONValue(v.minimum),"starts":JSONValue(v.starts),"ends":JSONValue(v.ends),"version":JSONValue(v.revision)]);}
void registerPrices(URLRouter router,IdentityService iam,AuditService audit,PriceService prices){
 audited(router,iam,audit,"GET","/api/v1/product-prices",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(prices is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(v;prices.list(k,req.query.get("product","")))rows~=dto(v);send(res,JSONValue(rows));}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/product-prices",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(prices is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}Price v;try{auto j=requestJson(req);v=Price(j["id"].str,j["product"].str,j["kind"].str,j["currency"].str,j["amountMinor"].get!long,j["minimum"].get!long,j["starts"].get!long,j["ends"].get!long,j["version"].get!long);}catch(Exception){send(res,JSONValue(["error":"invalid_price"]),400);return;}try{send(res,dto(prices.save(k,v)),v.id.length?200:201);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductConflict){send(res,JSONValue(["error":"version_conflict"]),409);}catch(InvalidPrice){send(res,JSONValue(["error":"invalid_price"]),422);}});
}
