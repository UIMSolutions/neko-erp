module neko.purchase.reporting.model;
import std.bigint : BigInt;
import std.conv : to;
class PurchaseReportForbidden : Exception { this(){super("forbidden");} }
struct PurchaseReportRow {
 string kind, id, organization, status, currency;
 string amountMinor;
 bool fullyAllocated, fullyReceived, anyReceived;
}
struct PurchaseReportBucket {
 string kind, status, currency;
 long count;
 BigInt amount;
}
struct PurchaseReport {
 PurchaseReportBucket[] buckets;
 long receiptVisible, fullyAllocated, fullyReceived, partiallyReceived;
}
PurchaseReport summarize(PurchaseReportRow[] rows){
 PurchaseReport result;
 foreach(r;rows){
  if(r.kind=="fulfillment"){
   result.receiptVisible++;
   if(r.fullyAllocated)result.fullyAllocated++;
   if(r.fullyReceived)result.fullyReceived++;
   else if(r.anyReceived)result.partiallyReceived++;
   continue;
  }
  bool found;
  foreach(ref b;result.buckets)if(b.kind==r.kind&&b.status==r.status&&b.currency==r.currency){b.count++;b.amount+=BigInt(r.amountMinor);found=true;break;}
  if(!found){PurchaseReportBucket b;b.kind=r.kind;b.status=r.status;b.currency=r.currency;b.count=1;b.amount=BigInt(r.amountMinor);result.buckets~=b;}
 }
 return result;
}
unittest {
 auto r=summarize([PurchaseReportRow("order","a","purchase","released","EUR","9223372036854775807"),PurchaseReportRow("order","b","purchase","released","EUR","1"),PurchaseReportRow("order","c","purchase","released","USD","1"),PurchaseReportRow("fulfillment","a","purchase","released","EUR","0",true,false,true)]);
 assert(r.buckets.length==2 && to!string(r.buckets[0].amount)=="9223372036854775808");
 assert(r.receiptVisible==1&&r.fullyAllocated==1&&r.fullyReceived==0&&r.partiallyReceived==1);
}
