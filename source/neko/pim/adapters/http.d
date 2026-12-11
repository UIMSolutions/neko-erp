module neko.pim.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.pim.domain.model;
import neko.pim.application.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import neko.authorization.domain.model : Resource;
import std.json : JSONValue;
private JSONValue dto(Product p){return JSONValue(["id":JSONValue(p.id),"number":JSONValue(p.number),"name":JSONValue(p.name),"organization":JSONValue(p.organization),"kind":JSONValue(p.kind),"unit":JSONValue(p.unit),"version":JSONValue(p.revision),"status":JSONValue(p.status)]);}
void registerProducts(URLRouter router,IdentityService iam,AuditService audit,ProductService products){
 audited(router,iam,audit,"GET","/api/v1/products",(HTTPServerRequest req, HTTPServerResponse res) {
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
  if(!iam.allowed(k,"pim.products.read")){send(res,JSONValue(["error":"forbidden"]),403);return;}
  if(products is null){send(res,JSONValue(["enabled":JSONValue(false)]));return;}
  try{JSONValue[] rows;foreach(p;products.list(k))rows~=dto(p);send(res,JSONValue(["enabled":JSONValue(true),"items":JSONValue(rows)]));}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
 });
 audited(router,iam,audit,"GET","/api/v1/product-organizations",(HTTPServerRequest req, HTTPServerResponse res) {
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
  auto f=iam.accessFilter(k,"pim.products.create");if(!f.granted){send(res,JSONValue(["error":"forbidden"]),403);return;}
  JSONValue[] rows;if(f.allows(Resource(f.tenant,"")))rows~=JSONValue(["id":"","name":"—"]);foreach(o;iam.organizations(f.tenant))if(f.allows(Resource(f.tenant,o.id)))rows~=JSONValue(["id":o.id,"name":o.name]);send(res,JSONValue(rows));
 });
 audited(router,iam,audit,"POST","/api/v1/products",(HTTPServerRequest req, HTTPServerResponse res) {
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
  Product p;try{auto j=requestJson(req);p=Product(j["id"].str,"",j["name"].str,j["organization"].str,j["kind"].str,j["unit"].str,j["version"].get!long);if("status" in j)p.status=j["status"].str;}catch(Exception){send(res,JSONValue(["error":"invalid_product"]),400);return;}
  if(!iam.allowed(k,p.id.length?"pim.products.update":"pim.products.create")){send(res,JSONValue(["error":"forbidden"]),403);return;}
  if(products is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
  try{send(res,dto(products.save(k,p,res.headers.get("X-Request-ID",""))),p.id.length?200:201);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductConflict){send(res,JSONValue(["error":"version_conflict"]),409);}catch(InvalidProduct){send(res,JSONValue(["error":"invalid_product"]),422);}
 });
}
