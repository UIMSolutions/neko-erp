module neko.preferences.adapters.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import neko.preferences.application.service;
import neko.preferences.domain.model;
import std.json : JSONValue;
void registerPreferences(URLRouter router,IdentityService iam,AuditService audit,PreferenceService prefs){
    audited(router,iam,audit,"GET","/api/v1/preferences",(HTTPServerRequest req, HTTPServerResponse res) {
        auto s=iam.context(token(req));
        if(!s.user.length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        auto p=prefs is null?Preferences.init:prefs.load(s.tenant,s.user);
        send(res,JSONValue(["enabled":JSONValue(prefs !is null),"language":JSONValue(p.language),"theme":JSONValue(p.theme),"polling":JSONValue(p.polling)]));
    });
    audited(router,iam,audit,"POST","/api/v1/preferences",(HTTPServerRequest req, HTTPServerResponse res) {
        auto s=iam.context(token(req));
        if(!s.user.length){send(res,JSONValue(["error":"unauthorized"]),401);return;}
        if(prefs is null){send(res,JSONValue(["error":"postgres_required"]),409);return;}
        Preferences p;
        try {auto j=requestJson(req);p=Preferences(j["language"].str,j["theme"].str,j["polling"].get!bool);}
        catch(Exception){send(res,JSONValue(["error":"invalid_preferences"]),422);return;}
        if((p.language!="de"&&p.language!="en")||(p.theme!="light"&&p.theme!="dark")){send(res,JSONValue(["error":"invalid_preferences"]),422);return;}
        prefs.save(s.tenant,s.user,p);
        send(res,JSONValue(["status":"ok"]));
    });
}
