module neko.pim.categories.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.pim.categories.model;
import neko.pim.categories.service;
import neko.pim.application.service : ProductForbidden;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(Category c){return JSONValue(["id":c.id,"parent":c.parent,"de":c.de,"en":c.en]);}
void registerCategories(URLRouter router,IdentityService iam,AuditService audit,CategoryService categories){
 audited(router,iam,audit,"GET","/api/v1/categories",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(categories is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(c;categories.list(k))rows~=dto(c);send(res,JSONValue(rows));}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/categories",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(categories is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}Category c;try{auto j=requestJson(req);c=Category("",j["parent"].str,j["de"].str,j["en"].str);}catch(Exception){send(res,JSONValue(["error":"invalid_category"]),400);return;}try{send(res,dto(categories.create(k,c)),201);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(InvalidCategory){send(res,JSONValue(["error":"invalid_category"]),422);}});
 audited(router,iam,audit,"GET","/api/v1/product-categories",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(categories is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{send(res,JSONValue(categories.assigned(k,req.query.get("product",""))));}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/product-categories",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(categories is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}string p,c;try{auto j=requestJson(req);p=j["product"].str;c=j["category"].str;}catch(Exception){send(res,JSONValue(["error":"invalid_category"]),400);return;}try{categories.assign(k,p,c);send(res,JSONValue(["ok":true]));}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(InvalidCategory){send(res,JSONValue(["error":"invalid_category"]),422);}});
}
