module neko.purchase.supplierquotes.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.purchase.supplierquotes.model;
import neko.purchase.supplierquotes.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
import std.conv : to;
private JSONValue dto(SupplierQuote q){JSONValue[] ls;foreach(l;q.lines)ls~=JSONValue(["lineNo":JSONValue(l.lineNo),"quantity":JSONValue(l.quantity),"amountMinor":JSONValue(to!string(l.amountMinor)),"leadDays":JSONValue(l.leadDays)]);return JSONValue(["id":JSONValue(q.id),"number":JSONValue(q.number),"rfqId":JSONValue(q.rfqId),"supplier":JSONValue(q.supplier),"supplierName":JSONValue(q.supplierName),"currency":JSONValue(q.currency),"created":JSONValue(q.created),"validUntil":JSONValue(q.validUntil),"totalMinor":JSONValue(to!string(q.total())),"lines":JSONValue(ls)]);}
void registerSupplierQuotes(URLRouter router,IdentityService iam,AuditService audit,SupplierQuoteService service){
 audited(router,iam,audit,"GET","/api/v1/purchase-supplier-quotes",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}try{JSONValue[] rows;foreach(q;service.list(k,req.query.get("rfq","")))rows~=dto(q);send(res,JSONValue(rows));}catch(SupplierQuoteForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/purchase-supplier-quotes",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}if(service is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}SupplierQuote q;try{auto j=requestJson(req);q.rfqId=j["rfqId"].str;q.supplier=j["supplier"].str;q.currency=j["currency"].str;q.validUntil=j["validUntil"].get!long;foreach(l;j["lines"].array){if(q.lines.length>=20)throw new InvalidSupplierQuote;q.lines~=SupplierQuoteLine(l["lineNo"].get!long,l["quantity"].get!long,to!long(l["amountMinor"].str),l["leadDays"].get!long);}}catch(Exception){send(res,JSONValue(["error":"invalid_supplier_quote"]),400);return;}try{send(res,dto(service.create(k,q,res.headers.get("X-Request-ID",""))),201);}catch(SupplierQuoteForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(SupplierQuoteConflict){send(res,JSONValue(["error":"supplier_quote_conflict"]),409);}catch(InvalidSupplierQuote){send(res,JSONValue(["error":"invalid_supplier_quote"]),422);}});
}
