module neko.sales.reporting.model;
import std.bigint : BigInt;
import std.conv : to;
class ReportForbidden : Exception { this(){super("forbidden");} }
struct ReportRow {
 string kind, id, organization, status, currency;
 string amountMinor;
 bool fullyAllocated, fullyShipped;
}
struct ReportBucket {
 string kind, status, currency;
 long count;
 BigInt amount;
}
struct SalesReport {
 ReportBucket[] buckets;
 long deliveryVisible, fullyAllocated, fullyShipped;
}
SalesReport summarize(ReportRow[] rows){
 SalesReport result;
 foreach(r;rows){
  if(r.kind=="fulfillment"){
   result.deliveryVisible++;
   if(r.fullyAllocated)result.fullyAllocated++;
   if(r.fullyShipped)result.fullyShipped++;
   continue;
  }
  bool found;
  foreach(ref b;result.buckets)if(b.kind==r.kind&&b.status==r.status&&b.currency==r.currency){b.count++;b.amount+=BigInt(r.amountMinor);found=true;break;}
  if(!found){ReportBucket b;b.kind=r.kind;b.status=r.status;b.currency=r.currency;b.count=1;b.amount=BigInt(r.amountMinor);result.buckets~=b;}
 }
 return result;
}
unittest {
 auto r=summarize([ReportRow("order","a","sales","released","EUR","9223372036854775807"),ReportRow("order","b","sales","released","EUR","1"),ReportRow("order","c","sales","released","USD","1"),ReportRow("fulfillment","a","sales","released","EUR","0",true,false)]);
 assert(r.buckets.length==2 && to!string(r.buckets[0].amount)=="9223372036854775808");
 assert(r.deliveryVisible==1&&r.fullyAllocated==1&&r.fullyShipped==0);
}
