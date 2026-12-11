module neko.purchase.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.purchase.domain.model;
import neko.purchase.application.service;
import neko.crm.application.service : CustomerForbidden;
import neko.pim.application.service : ProductForbidden;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
import std.conv : to;
private JSONValue dto(PurchaseOrder o){
 JSONValue[] lines;foreach(l;o.lines)lines~=JSONValue(["product":JSONValue(l.product),"number":JSONValue(l.number),"name":JSONValue(l.name),"unit":JSONValue(l.unit),"supplierSku":JSONValue(l.supplierSku),"quantity":JSONValue(l.quantity),"leadDays":JSONValue(l.leadDays),"minimum":JSONValue(l.minimum),"amountMinor":JSONValue(to!string(l.amountMinor)),"totalMinor":JSONValue(to!string(l.total()))]);
 return JSONValue(["id":JSONValue(o.id),"number":JSONValue(o.number),"organization":JSONValue(o.organization),"supplier":JSONValue(o.supplier),"supplierName":JSONValue(o.supplierName),"requisitionId":JSONValue(o.requisitionId),"supplierQuoteId":JSONValue(o.supplierQuoteId),"awardReason":JSONValue(o.awardReason),"currency":JSONValue(o.currency),"status":JSONValue(o.status),"version":JSONValue(o.revision),"cancellationReason":JSONValue(o.cancellationReason),"created":JSONValue(o.created),"totalMinor":JSONValue(to!string(o.total())),"lines":JSONValue(lines)]);
}
void registerPurchase(URLRouter router,IdentityService iam,AuditService audit,PurchaseService orders){
 audited(router,iam,audit,"POST","/api/v1/purchase-supplier-quotes/award",(HTTPServerRequest req, HTTPServerResponse res) {
 auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(orders is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
 string id,reason;long revision;try{auto j=requestJson(req);id=j["id"].str;reason=j["reason"].str;revision=j["version"].get!long;}catch(Exception){send(res,JSONValue(["error":"invalid_purchase"]),400);return;}
 try{send(res,dto(orders.award(k,id,revision,reason,res.headers.get("X-Request-ID",""))),201);}catch(PurchaseForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(PurchaseConflict){send(res,JSONValue(["error":"purchase_source_changed"]),409);}catch(InvalidPurchase){send(res,JSONValue(["error":"invalid_purchase"]),422);}
 });
 audited(router,iam,audit,"GET","/api/v1/purchase-orders",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(orders is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(o;orders.list(k))rows~=dto(o);send(res,JSONValue(rows));}catch(PurchaseForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/purchase-orders",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(orders is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
 string supplier,currency;PurchaseRequestLine[] lines;try{auto j=requestJson(req);supplier=j["supplier"].str;currency=j["currency"].str;foreach(l;j["lines"].array){if(lines.length>=20){send(res,JSONValue(["error":"invalid_purchase"]),422);return;}lines~=PurchaseRequestLine(l["product"].str,l["quantity"].get!long);}}catch(Exception){send(res,JSONValue(["error":"invalid_purchase"]),400);return;}
 try{send(res,dto(orders.create(k,supplier,currency,lines,res.headers.get("X-Request-ID",""))),201);}catch(PurchaseForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(PurchaseConflict){send(res,JSONValue(["error":"purchase_source_changed"]),409);}catch(InvalidPurchase){send(res,JSONValue(["error":"invalid_purchase"]),422);}});
 audited(router,iam,audit,"POST","/api/v1/purchase-requisitions/convert",(HTTPServerRequest req, HTTPServerResponse res) {
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(orders is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
  string id,supplier,currency;long revision;try{auto j=requestJson(req);id=j["id"].str;supplier=j["supplier"].str;currency=j["currency"].str;revision=j["version"].get!long;}catch(Exception){send(res,JSONValue(["error":"invalid_purchase"]),400);return;}
  try{send(res,dto(orders.convert(k,id,revision,supplier,currency,res.headers.get("X-Request-ID",""))),201);}catch(PurchaseForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(PurchaseConflict){send(res,JSONValue(["error":"purchase_source_changed"]),409);}catch(InvalidPurchase){send(res,JSONValue(["error":"invalid_purchase"]),422);}
 });
 audited(router,iam,audit,"POST","/api/v1/purchase-orders/transition",(HTTPServerRequest req, HTTPServerResponse res) {
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(orders is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
  string id,target,reason;long revision;try{auto j=requestJson(req);id=j["id"].str;target=j["status"].str;reason=j["reason"].str;revision=j["version"].get!long;}catch(Exception){send(res,JSONValue(["error":"invalid_purchase"]),400);return;}
  try{orders.transition(k,id,target,reason,revision,res.headers.get("X-Request-ID",""));send(res,JSONValue(["status":target]));}catch(PurchaseForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(PurchaseConflict){send(res,JSONValue(["error":"purchase_source_changed"]),409);}catch(InvalidPurchase){send(res,JSONValue(["error":"invalid_purchase"]),422);}
 });
}
