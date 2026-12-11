module neko.events.adapters.postgres;
import neko.events.domain.model;
import neko.events.application.ports;
import neko.persistence.adapters.postgres;
import std.exception : enforce;
import std.conv : to;
final class PostgresEvents : EventWriter, EventDispatcher {
    private Postgres db;
    private EventHandler bus;
    this(Postgres db, EventHandler bus) { this.db=db; this.bus=bus; }
    void append(IntegrationEvent event) {
        db.scopedQuery(event.tenant,"INSERT INTO neko_outbox(id,tenant,event_type,payload) VALUES($1,$2,$3,CAST($4 AS jsonb))",[event.id,event.tenant,event.eventType,event.payload]);
    }
    FailedEvent[] failed(string tenant){
        enforce(tenant.length!=0,"tenant_required");
        FailedEvent[] result;
        foreach(r;db.scopedQuery(tenant,"SELECT id,event_type,attempts FROM neko_outbox WHERE tenant=$1 AND failed_at IS NOT NULL AND published_at IS NULL ORDER BY failed_at,id LIMIT 100",[tenant])) result~=FailedEvent(r[0],r[1],to!int(r[2]));
        return result;
    }
    bool retry(string tenant,string id){
        enforce(tenant.length && id.length && id.length<=64,"invalid_retry");
        return db.scopedQuery(tenant,"UPDATE neko_outbox SET attempts=0,failed_at=NULL,next_attempt_at=now() WHERE tenant=$1 AND id=$2 AND failed_at IS NOT NULL AND published_at IS NULL RETURNING id",[tenant,id]).length==1;
    }
    bool dispatchOne(string tenant) {
        enforce(tenant.length != 0,"tenant_required");
        bool found;
        db.transaction({
            auto rows=db.scopedQuery(tenant,"SELECT id,tenant,event_type,payload::text FROM neko_outbox WHERE tenant=$1 AND published_at IS NULL AND failed_at IS NULL AND next_attempt_at<=now() ORDER BY created_at,id LIMIT 1 FOR UPDATE SKIP LOCKED",[tenant]);
            if(!rows.length) return;
            found=true;
            auto r=rows[0];
            db.query("SAVEPOINT event_handler");
            try {
                bus.handle(IntegrationEvent(r[0],r[1],r[2],r[3]));
                db.query("RELEASE SAVEPOINT event_handler");
            } catch(Exception) {
                db.query("ROLLBACK TO SAVEPOINT event_handler");
                db.query("RELEASE SAVEPOINT event_handler");
                db.scopedQuery(tenant,"UPDATE neko_outbox SET attempts=attempts+1,next_attempt_at=now()+interval '30 seconds',failed_at=CASE WHEN attempts+1>=5 THEN now() ELSE NULL END WHERE tenant=$1 AND id=$2",[tenant,r[0]]);
                return;
            }
            db.scopedQuery(tenant,"UPDATE neko_outbox SET published_at=now() WHERE tenant=$1 AND id=$2",[tenant,r[0]]);
        });
        return found;
    }
}
// Only transactional database effects are allowed in this local handler.
final class ReceiptHandler : EventHandler {
    private Postgres db;
    this(Postgres db){this.db=db;}
    void handle(IntegrationEvent event){
        db.scopedQuery(event.tenant,"INSERT INTO neko_event_receipts(tenant,event_id,event_type) VALUES($1,$2,$3) ON CONFLICT(tenant,event_id) DO NOTHING",[event.tenant,event.id,event.eventType]);
    }
}
