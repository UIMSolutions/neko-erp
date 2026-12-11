module neko.pim.suppliers.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.pim.suppliers.model;
import neko.pim.suppliers.service;
import neko.pim.application.service : ProductForbidden,ProductConflict;
import neko.iam.application.service;
import neko.crm.application.service : CustomerForbidden;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(Supplier v){return JSONValue(["id":JSONValue(v.id),"product":JSONValue(v.product),"sku":JSONValue(v.sku),"partner":JSONValue(v.partner),"leadDays":JSONValue(v.leadDays),"minimum":JSONValue(v.minimum),"version":JSONValue(v.revision)]);}
void registerSuppliers(URLRouter router,IdentityService iam,AuditService audit,SupplierService suppliers){
 audited(router,iam,audit,"GET","/api/v1/product-suppliers",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(suppliers is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(v;suppliers.list(k,req.query.get("product","")))rows~=dto(v);send(res,JSONValue(rows));}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/product-suppliers",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(suppliers is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}Supplier v;try{auto j=requestJson(req);v=Supplier(j["id"].str,j["product"].str,j["partner"].str,j["sku"].str,j["leadDays"].get!long,j["minimum"].get!long,j["version"].get!long);}catch(Exception){send(res,JSONValue(["error":"invalid_supplier"]),400);return;}try{send(res,dto(suppliers.save(k,v)),v.id.length?200:201);}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductConflict){send(res,JSONValue(["error":"version_conflict"]),409);}catch(InvalidSupplier){send(res,JSONValue(["error":"invalid_supplier"]),422);}});
}
