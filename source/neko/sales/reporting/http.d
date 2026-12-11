module neko.sales.reporting.http;
import vibe.vibe;
import neko.sales.reporting.model;
import neko.sales.reporting.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
import std.conv : to;
void registerReports(URLRouter router,IdentityService iam,AuditService audit,ReportService svc){
 audited(router,iam,audit,"GET","/api/v1/sales-report",(HTTPServerRequest req, HTTPServerResponse res) {
  auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
  if(svc is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
  try{auto report=svc.read(k);JSONValue[] buckets;
   foreach(b;report.buckets)buckets~=JSONValue(["kind":JSONValue(b.kind),"status":JSONValue(b.status),"currency":JSONValue(b.currency),"count":JSONValue(b.count),"amountMinor":JSONValue(to!string(b.amount))]);
   send(res,JSONValue(["buckets":JSONValue(buckets),"deliveryVisible":JSONValue(report.deliveryVisible),"fullyAllocated":JSONValue(report.fullyAllocated),"fullyShipped":JSONValue(report.fullyShipped)]));
  }catch(ReportForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
 });
}
