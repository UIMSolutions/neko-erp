module neko.preferences.application.service;
import neko.preferences.application.ports;
import neko.preferences.domain.model;
import std.exception : enforce;
final class PreferenceService {
    private PreferenceStore store;
    this(PreferenceStore store){this.store=store;}
    Preferences load(string tenant,string user){enforce(tenant.length && user.length);return store.load(tenant,user);}
    void save(string tenant,string user,Preferences p){
        enforce(tenant.length && user.length);
        enforce((p.language=="de"||p.language=="en") && (p.theme=="light"||p.theme=="dark"),"invalid_preferences");
        store.save(tenant,user,p);
    }
}
