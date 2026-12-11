module neko.purchase.rfq.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.purchase.rfq.model;
import neko.purchase.rfq.service;
import neko.crm.application.service : CustomerForbidden;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
private JSONValue dto(Rfq r){JSONValue[] ss;foreach(s;r.suppliers)ss~=JSONValue(["id":s.id,"name":s.name]);return JSONValue(["id":JSONValue(r.id),"number":JSONValue(r.number),"requisitionId":JSONValue(r.requisitionId),"organization":JSONValue(r.organization),"created":JSONValue(r.created),"deadline":JSONValue(r.deadline),"suppliers":JSONValue(ss)]);}
void registerRfqs(URLRouter router,IdentityService iam,AuditService audit,RfqService service){
 audited(router,iam,audit,"GET","/api/v1/purchase-rfqs",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(r;service.list(k))rows~=dto(r);send(res,JSONValue(rows));}catch(RfqForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/purchase-rfqs",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}string id;string[] suppliers;long deadline;try{auto j=requestJson(req);id=j["requisitionId"].str;deadline=j["deadline"].get!long;foreach(s;j["suppliers"].array){if(suppliers.length>=20){send(res,JSONValue(["error":"invalid_rfq"]),422);return;}suppliers~=s.str;}}catch(Exception){send(res,JSONValue(["error":"invalid_rfq"]),400);return;}try{send(res,dto(service.create(k,id,suppliers,deadline,res.headers.get("X-Request-ID",""))),201);}catch(RfqForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(RfqConflict){send(res,JSONValue(["error":"rfq_conflict"]),409);}catch(InvalidRfq){send(res,JSONValue(["error":"invalid_rfq"]),422);}});
}
