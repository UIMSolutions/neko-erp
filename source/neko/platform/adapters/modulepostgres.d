module neko.platform.adapters.modulepostgres;
import neko.platform.moduleaccess;
import neko.persistence.adapters.postgres;
import std.exception : enforce;
final class PostgresModuleAccess : ModuleAccess {
    private Postgres db;
    this(Postgres db){this.db=db;}
    bool enabled(string tenant,string id){return tenant.length!=0 && db.scopedQuery(tenant,"SELECT module_id FROM neko_module_disabled WHERE tenant=$1 AND module_id=$2",[tenant,id]).length==0;}
    void setEnabled(string tenant,string id,bool enabled){
        enforce(tenant.length!=0 && (id=="crm" || id=="fleet" || id=="education" || id=="sustainability"),"protected_or_unknown_module");
        if(enabled) db.scopedQuery(tenant,"DELETE FROM neko_module_disabled WHERE tenant=$1 AND module_id=$2",[tenant,id]);
        else db.scopedQuery(tenant,"INSERT INTO neko_module_disabled(tenant,module_id) VALUES($1,$2) ON CONFLICT DO NOTHING",[tenant,id]);
    }
}
