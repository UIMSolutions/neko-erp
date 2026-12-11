module neko.audit.adapters.http;
import vibe.vibe;
import neko.platform.adapters.securityheaders;
import neko.audit.application.service;
import neko.iam.application.service;
import std.json : JSONValue;
import std.uuid : randomUUID;
import std.conv : to;
import std.stdio : stderr;
import std.algorithm : startsWith;

private string bearer(HTTPServerRequest req) {
    auto h=req.headers.get("Authorization", "");
    return h.startsWith("Bearer ") ? h[7..$] : "";
}
private void errorResponse(HTTPServerResponse res,int status,string error) {
    res.statusCode=status;res.headers["Cache-Control"]="no-store";
    res.writeBody(JSONValue(["error":error]).toString(),"application/json");
}
// Route names are fixed server constants. Never log headers, bodies, passwords or tokens.
void audited(URLRouter router,IdentityService iam,AuditService audit,string method,string path,void delegate(HTTPServerRequest,HTTPServerResponse) handler) {
    auto wrapped=(HTTPServerRequest req,HTTPServerResponse res) {
        securityHeaders(res);
        auto ctx=iam.context(bearer(req));
        string tenant=ctx.tenant.length?ctx.tenant:"system";
        string actor=ctx.user.length?ctx.user:"anonymous";
        auto correlation=randomUUID().toString();
        auto action=method~" "~path;
        res.headers["X-Request-ID"]=correlation;
        try { audit.record(tenant,actor,action,"attempt","pending",correlation); }
        catch(Exception) { errorResponse(res,503,"audit_unavailable");return; }
        bool failed;
        void recordResult() {
            try {
                int status=res.statusCode;
                audit.record(tenant,actor,action,"result",failed?"internal_error":to!string(status),correlation);
            } catch(Exception) { stderr.writeln("audit_result_failed ",correlation); }
        }
        scope(exit) recordResult();
        try { handler(req,res); }
        catch(Exception e) {
            failed=true;
            // Preserve the framework's exception handling; record a distinct failure.
            try { audit.record(tenant,actor,action,"exception","internal_error",correlation); }
            catch(Exception) { stderr.writeln("audit_exception_failed ",correlation); }
            throw e;
        }
    };
    if(method=="GET")router.get(path,wrapped);else router.post(path,wrapped);
}
void registerAudit(URLRouter router,IdentityService iam,AuditService audit) {
    audited(router,iam,audit,"GET","/api/v1/audit",(HTTPServerRequest req, HTTPServerResponse res) {
        auto k=bearer(req);auto tenant=iam.tenant(k);
        if(!tenant.length){errorResponse(res,401,"unauthorized");return;}
        if(!iam.allowed(k,"audit.events.read")){errorResponse(res,403,"forbidden");return;}
        long before;uint limit=100;
        try { before=to!long(req.query.get("before","0"));limit=to!uint(req.query.get("limit","100")); }
        catch(Exception){errorResponse(res,400,"invalid_audit_query");return;}
        if(before<0||limit==0||limit>200){errorResponse(res,400,"invalid_audit_query");return;}
        JSONValue[] rows;
        foreach(e;audit.list(tenant,before,limit))
            rows~=JSONValue(["sequence":JSONValue(e.sequence),"timestamp":JSONValue(e.timestamp),"actor":JSONValue(e.actor),"action":JSONValue(e.action),"phase":JSONValue(e.phase),"outcome":JSONValue(e.outcome),"correlation":JSONValue(e.correlation)]);
        res.headers["Cache-Control"]="no-store";
        res.writeBody(JSONValue(rows).toString(),"application/json");
    });
}
