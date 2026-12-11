module neko.units.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.units.domain.model;
import neko.units.application.service;
import neko.pim.application.service : ProductForbidden;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
import std.conv : to;
void registerUnits(URLRouter router,IdentityService iam,AuditService audit,UnitService service){
 audited(router,iam,audit,"GET","/api/v1/units",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}try{service.check(k);JSONValue[] rows;foreach(u;units)rows~=JSONValue(["code":u.code,"dimension":u.dimension,"factor":to!string(u.factor)]);send(res,JSONValue(rows));}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
 audited(router,iam,audit,"POST","/api/v1/units/convert",(HTTPServerRequest req, HTTPServerResponse res) {auto k=token(req);if(!iam.principal(k).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}try{service.check(k);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);return;}string a,b;long n,d;try{auto j=requestJson(req);a=j["from"].str;b=j["to"].str;n=to!long(j["numerator"].str);d=to!long(j["denominator"].str);}catch(Exception){send(res,JSONValue(["error":"invalid_unit_conversion"]),400);return;}try{auto q=service.calculate(k,a,b,n,d);send(res,JSONValue(["numerator":to!string(q.numerator),"denominator":to!string(q.denominator)]));}catch(InvalidUnit){send(res,JSONValue(["error":"invalid_unit_conversion"]),422);}catch(ProductForbidden){send(res,JSONValue(["error":"forbidden"]),403);}});
}
