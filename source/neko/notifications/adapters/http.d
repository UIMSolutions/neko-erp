module neko.notifications.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import neko.platform.adapters.securityheaders;
import neko.notifications.application.service;
import std.json : JSONValue;
void registerNotifications(URLRouter router,IdentityService iam,AuditService audit,NotificationService notifications){
    // Frequent polling is intentionally not logged as an audit attempt/result pair.
    router.get("/api/v1/notifications",(HTTPServerRequest req, HTTPServerResponse res) {
        securityHeaders(res);
        auto s=iam.context(token(req),false);
        if(!s.user.length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        auto before=req.query.get("before", "");
        if(before.length>64){send(res,JSONValue(["error":"invalid_cursor"]),400);return;}
        JSONValue[] rows; long unread;
        if(notifications !is null){
            foreach(n;notifications.list(s.tenant,s.user,before)) rows~=JSONValue(["id":JSONValue(n.id),"template":JSONValue(n.templateKey),"createdAt":JSONValue(n.createdAt),"read":JSONValue(n.read)]);
            unread=notifications.unread(s.tenant,s.user);
        }
        send(res,JSONValue(["enabled":JSONValue(notifications !is null),"items":JSONValue(rows),"unread":JSONValue(unread)]));
    });
    audited(router,iam,audit,"POST","/api/v1/notifications/read",(HTTPServerRequest req, HTTPServerResponse res) {
        auto s=iam.context(token(req));
        if(!s.user.length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(notifications is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        string[] ids;
        try {foreach(j;requestJson(req)["ids"].array) ids~=j.str; notifications.markRead(s.tenant,s.user,ids);}
        catch(Exception){send(res,JSONValue(["error":"notification_read_failed"]),422);return;}
        send(res,JSONValue(["status":"ok"]));
    });
}
