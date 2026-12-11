module neko.preferences.adapters.postgres;
import neko.preferences.application.ports;
import neko.preferences.domain.model;
import neko.persistence.adapters.postgres;
final class PostgresPreferences : PreferenceStore {
    private Postgres db;
    this(Postgres db){this.db=db;}
    Preferences load(string tenant,string user){
        auto rows=db.scopedQuery(tenant,"SELECT language,theme,polling::text FROM neko_preferences WHERE tenant=$1 AND username=$2",[tenant,user]);
        if(!rows.length)return Preferences.init;
        return Preferences(rows[0][0],rows[0][1],rows[0][2]=="true");
    }
    void save(string tenant,string user,Preferences p){
        db.scopedQuery(tenant,"INSERT INTO neko_preferences(tenant,username,language,theme,polling) VALUES($1,$2,$3,$4,$5::boolean) ON CONFLICT(tenant,username) DO UPDATE SET language=EXCLUDED.language,theme=EXCLUDED.theme,polling=EXCLUDED.polling",[tenant,user,p.language,p.theme,p.polling?"true":"false"]);
    }
}
