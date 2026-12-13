module neko.masterusage.http;
import vibe.vibe;
import std.json : JSONValue;
import neko.platform.adapters.requestjson : requestJson;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import neko.masterusage.service;
import neko.crm.application.service : CustomerForbidden;
import neko.pim.application.service : ProductForbidden;
void registerMasterUsage(URLRouter router,IdentityService iam,AuditService audit,MasterUsageService usage){
 audited(router,iam,audit,"POST","/api/v1/master-usage",(HTTPServerRequest req, HTTPServerResponse res){
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
  if(!iam.isAdmin(k)){send(res,JSONValue(["error":"forbidden"]),403);return;}
  if(usage is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
  string kind,id;try{auto j=requestJson(req);kind=j["kind"].str;id=j["id"].str;if((kind!="partner" && kind!="product")||!id.length||id.length>128)throw new Exception("invalid_object");}catch(Exception){send(res,JSONValue(["error":"invalid_object"]),400);return;}
  try{JSONValue[] rows;foreach(r;usage.report(k,iam.tenant(k),kind,id))rows~=JSONValue(["relation":r.relation,"field":r.field,"count":r.count]);send(res,JSONValue(["items":JSONValue(rows),"complete":JSONValue(false),"deletionAllowed":JSONValue(false)]));}
  catch(UsageForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
 });
}
