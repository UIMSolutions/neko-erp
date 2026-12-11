module neko.platform.moduleaccess;
interface ModuleAccess {
    bool enabled(string tenant,string id);
    void setEnabled(string tenant,string id,bool enabled);
}
final class AlwaysEnabled : ModuleAccess {
    bool enabled(string tenant,string id){return tenant.length!=0;}
    void setEnabled(string tenant,string id,bool enabled){throw new Exception("postgres_required");}
}
