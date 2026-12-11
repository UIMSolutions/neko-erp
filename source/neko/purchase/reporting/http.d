module neko.purchase.reporting.http;
import vibe.vibe;
import neko.purchase.reporting.model;
import neko.purchase.reporting.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
import std.conv : to;
void registerPurchaseReports(URLRouter router,IdentityService iam,AuditService audit,PurchaseReportService svc){
 audited(router,iam,audit,"GET","/api/v1/purchase-report",(HTTPServerRequest req, HTTPServerResponse res) {
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
  if(svc is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
  try{auto report=svc.read(k);JSONValue[] buckets;
   foreach(b;report.buckets)buckets~=JSONValue(["kind":JSONValue(b.kind),"status":JSONValue(b.status),"currency":JSONValue(b.currency),"count":JSONValue(b.count),"amountMinor":JSONValue(to!string(b.amount))]);
   send(res,JSONValue(["buckets":JSONValue(buckets),"receiptVisible":JSONValue(report.receiptVisible),"fullyAllocated":JSONValue(report.fullyAllocated),"fullyReceived":JSONValue(report.fullyReceived),"partiallyReceived":JSONValue(report.partiallyReceived)]));
  }catch(PurchaseReportForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
 });
}
