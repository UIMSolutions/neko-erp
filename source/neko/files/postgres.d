module neko.files.postgres;
import neko.files.model;
import neko.files.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
import std.datetime : Clock;

final class PostgresFiles : FileStore {
    private Postgres db;
    private enum columns="id,owner_type,owner_id,name,media_type,size,sha256,storage_key,scan_status,status,legal_hold,created_by,created,deleted_at,version,correction_reason";
    this(Postgres db){this.db=db;}
    private static StoredFile row(string[] r) {
        return StoredFile(r[0],r[1],r[2],r[3],r[4],to!long(r[5]),r[6],r[7],r[8],r[9],r[10]=="t",r[11],to!long(r[12]),to!long(r[13]),to!long(r[14]),r[15]);
    }
    private StoredFile[] rows(string tenant,string condition,string[] args) {
        StoredFile[] result;
        foreach(r;db.scopedQuery(tenant,"SELECT "~columns~" FROM neko_files WHERE tenant=$1 AND "~condition,tenant~args)) result~=row(r);
        return result;
    }
    // Fixed statements per type: owner types never reach SQL as text.
    private static string ownerSql(OwnerType type) {
        switch(type.id) {
            case "crm.partner": return "SELECT organization,status,0 FROM crm_customers WHERE tenant=$1 AND id=$2";
            case "pim.product": return "SELECT organization,status,0 FROM pim_products WHERE tenant=$1 AND id=$2";
            case "sales.order": return "SELECT organization,status,created FROM sales_orders WHERE tenant=$1 AND id=$2";
            case "purchase.order": return "SELECT organization,status,created FROM purchase_orders WHERE tenant=$1 AND id=$2";
            default: throw new FileInvalid("unknown_owner_type");
        }
    }
    private OwnerRecord owner(string tenant,OwnerType type,string id,bool lock) {
        auto r=db.scopedQuery(tenant,ownerSql(type)~(lock?" FOR SHARE":""),[tenant,id]);
        return r.length==1 ? OwnerRecord(true,r[0][0],r[0][1],to!long(r[0][2])) : OwnerRecord.init;
    }
    OwnerRecord owner(string tenant,OwnerType type,string id){return owner(tenant,type,id,false);}
    StoredFile[] list(string tenant,string ownerType,string ownerId) {
        return rows(tenant,"owner_type=$2 AND owner_id=$3 AND status<>'purging' ORDER BY created DESC,id LIMIT 500",[ownerType,ownerId]);
    }
    StoredFile find(string tenant,string id){auto r=rows(tenant,"id=$2",[id]);return r.length==1?r[0]:StoredFile.init;}
    long used(string tenant){return to!long(db.scopedQuery(tenant,"SELECT COALESCE(SUM(size),0) FROM neko_files WHERE tenant=$1",[tenant])[0][0]);}
    private void audit(string tenant,string actor,string action,string id,string correlation,string outcome="committed") {
        db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"file."~action~":"~id,"business",outcome,correlation,to!string(Clock.currTime.toUnixTime())]);
    }
    void insert(string tenant,StoredFile f,OwnerType type,string organization,long quota,string correlation) {
        db.transaction({
            // Serializes quota decisions of one tenant.
            db.scopedQuery(tenant,"SELECT pg_advisory_xact_lock(hashtext('neko.files:'||$1))::text",[tenant]);
            if(used(tenant)+f.size>quota) throw new FileConflict("quota_exceeded");
            auto o=owner(tenant,type,f.ownerId,true);
            if(!o.found || o.organization!=organization || o.status=="archived") throw new FileConflict("owner_changed");
            db.scopedQuery(tenant,"INSERT INTO neko_files(tenant,id,owner_type,owner_id,name,media_type,size,sha256,storage_key,scan_status,created_by,created) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)",
                [tenant,f.id,f.ownerType,f.ownerId,f.name,f.mediaType,to!string(f.size),f.sha256,f.key,f.scan,f.createdBy,to!string(f.created)]);
            audit(tenant,f.createdBy,"uploaded",f.id,correlation);
        });
    }
    bool setDeleted(string tenant,StoredFile f,bool deleted,long now,string correction,string actor,string correlation) {
        bool changed;
        db.transaction({
            changed=db.scopedQuery(tenant,"UPDATE neko_files SET status=$4,deleted_at=$5,correction_reason=$7,version=version+1 WHERE tenant=$1 AND id=$2 AND version=$3 AND status=$6 AND ($4='active' OR NOT legal_hold) RETURNING id",
                [tenant,f.id,to!string(f.revision),deleted?"deleted":"active",to!string(deleted?now:0),f.status,correction]).length==1;
            // The row disappears with the purge, so the audit log keeps the reason.
            if(changed && correction.length) audit(tenant,actor,"corrected",f.id,correlation,correction);
            else if(changed) audit(tenant,actor,deleted?"deleted":"restored",f.id,correlation);
        });
        return changed;
    }
    bool setHold(string tenant,StoredFile f,bool hold,string actor,string correlation) {
        bool changed;
        db.transaction({
            changed=db.scopedQuery(tenant,"UPDATE neko_files SET legal_hold=$4::boolean,version=version+1 WHERE tenant=$1 AND id=$2 AND version=$3 AND status<>'purging' RETURNING id",
                [tenant,f.id,to!string(f.revision),hold?"true":"false"]).length==1;
            if(changed) audit(tenant,actor,hold?"hold_set":"hold_released",f.id,correlation);
        });
        return changed;
    }
    void recordDownload(string tenant,StoredFile f,string actor,string correlation){db.transaction({audit(tenant,actor,"downloaded",f.id,correlation);});}
    StoredFile[] purgeable(string tenant,long deletedBefore) {
        return rows(tenant,"NOT legal_hold AND (status='purging' OR (status='deleted' AND deleted_at<$2)) ORDER BY deleted_at,id LIMIT 200",[to!string(deletedBefore)]);
    }
    bool startPurge(string tenant,StoredFile f) {
        return db.scopedQuery(tenant,"UPDATE neko_files SET status='purging',version=version+1 WHERE tenant=$1 AND id=$2 AND version=$3 AND status='deleted' AND NOT legal_hold RETURNING id",[tenant,f.id,to!string(f.revision)]).length==1;
    }
    void finishPurge(string tenant,StoredFile f) {
        db.transaction({
            if(db.scopedQuery(tenant,"DELETE FROM neko_files WHERE tenant=$1 AND id=$2 AND status='purging' RETURNING id",[tenant,f.id]).length==1)
                audit(tenant,"system","purged",f.id,"maintenance");
        });
    }
    StoredFile[] unscanned(string tenant){return rows(tenant,"status='active' AND scan_status IN ('failed','not_scanned') ORDER BY created,id LIMIT 50",[]);}
    void setScan(string tenant,StoredFile f,string result) {
        db.scopedQuery(tenant,"UPDATE neko_files SET scan_status=$4,version=version+1 WHERE tenant=$1 AND id=$2 AND version=$3",[tenant,f.id,to!string(f.revision),result]);
    }
    bool knownKey(string tenant,string key){return db.scopedQuery(tenant,"SELECT id FROM neko_files WHERE tenant=$1 AND storage_key=$2",[tenant,key]).length!=0;}
}
