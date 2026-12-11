module neko.dataexchange.adapters.http;
import vibe.vibe;
import neko.dataexchange.application.service;
import neko.dataexchange.domain.csv;
import neko.crm.application.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
void registerExchange(URLRouter router,IdentityService iam,AuditService audit,ExchangeService service){
    audited(router,iam,audit,"GET","/api/v1/exchange/export",(req,res){
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        try{send(res,JSONValue(["csv":service.exportCsv(token(req))]));}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(InvalidCsv){send(res,JSONValue(["error":"export_limit"]),422);}
    });
    audited(router,iam,audit,"POST","/api/v1/exchange/import",(req,res){
        if(!iam.principal(token(req)).length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        string csv;bool dryRun;try{auto j=req.json;csv=j["csv"].str;dryRun=j["dryRun"].get!bool;}catch(Exception){send(res,JSONValue(["error":"invalid_csv"]),400);return;}
        try{JSONValue[] rows;foreach(r;service.importCsv(token(req),csv,dryRun,res.headers.get("X-Request-ID","")))rows~=JSONValue(["row":JSONValue(cast(long)r.row),"status":JSONValue(r.status),"id":JSONValue(r.id)]);send(res,JSONValue(["rows":JSONValue(rows)]));}catch(CustomerForbidden){send(res,JSONValue(["error":"forbidden"]),403);}catch(InvalidCsv){send(res,JSONValue(["error":"invalid_csv"]),422);}
    });
}
