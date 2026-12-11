module neko.pim.variants.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.pim.variants.model : ProductVariant = Variant, InvalidVariant;
import neko.pim.variants.service;
import neko.pim.application.service : ProductForbidden,ProductConflict;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(ProductVariant v){return JSONValue(["id":JSONValue(v.id),"product":JSONValue(v.product),"sku":JSONValue(v.sku),"name":JSONValue(v.name),"color":JSONValue(v.color),"size":JSONValue(v.size),"version":JSONValue(v.revision)]);}
void registerVariants(URLRouter router,IdentityService iam,AuditService audit,VariantService variants){
 audited(router,iam,audit,"GET","/api/v1/product-variants",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(variants is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(v;variants.list(k,req.query.get("product","")))rows~=dto(v);send(res,JSONValue(rows));}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/product-variants",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(variants is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}ProductVariant v;try{auto j=requestJson(req);v=ProductVariant(j["id"].str,j["product"].str,j["sku"].str,j["name"].str,j["color"].str,j["size"].str,j["version"].get!long);}catch(Exception){send(res,JSONValue(["error":"invalid_variant"]),400);return;}try{send(res,dto(variants.save(k,v)),v.id.length?200:201);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductConflict){send(res,JSONValue(["error":"version_conflict"]),409);}catch(InvalidVariant){send(res,JSONValue(["error":"invalid_variant"]),422);}});
}
