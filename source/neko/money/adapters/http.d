module neko.money.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.money.domain.model;
import neko.money.application.service;
import neko.sales.domain.model : OrderForbidden;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
import std.conv : to;
void registerCalculation(URLRouter router,IdentityService iam,AuditService audit,CalculationService service){
 audited(router,iam,audit,"POST","/api/v1/sales-calculation",(HTTPServerRequest req, HTTPServerResponse res) {
 auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
 try{service.check(k);}catch(OrderForbidden){send(res,JSONValue(["error":"forbidden"]),403);return;}
 long p,q,d,t;try{auto j=requestJson(req);p=to!long(j["unitMinor"].str);q=to!long(j["quantity"].str);d=to!long(j["discountBps"].str);t=to!long(j["taxBps"].str);}catch(Exception){send(res,JSONValue(["error":"invalid_calculation"]),400);return;}
 try{auto c=service.calculate(k,p,q,d,t);send(res,JSONValue(["subtotal":to!string(c.subtotal),"discount":to!string(c.discount),"net":to!string(c.net),"tax":to!string(c.tax),"gross":to!string(c.gross)]));}catch(InvalidCalculation){send(res,JSONValue(["error":"invalid_calculation"]),422);}catch(OrderForbidden){send(res,JSONValue(["error":"forbidden"]),403);}
 });
}
