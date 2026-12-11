module neko.notifications.adapters.postgres;
import neko.notifications.application.ports;
import neko.notifications.domain.model;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresNotifications : NotificationStore {
    private Postgres db;
    this(Postgres db){this.db=db;}
    void append(string tenant,string recipient,string eventId,string templateKey){
        db.scopedQuery(tenant,"INSERT INTO neko_notifications(tenant,recipient,event_id,template) VALUES($1,$2,$3,$4) ON CONFLICT(tenant,recipient,event_id) DO NOTHING",[tenant,recipient,eventId,templateKey]);
    }
    Notification[] list(string tenant,string recipient,string before){
        Notification[] result;
        foreach(r;db.scopedQuery(tenant,"SELECT event_id,template,to_char(created_at AT TIME ZONE 'UTC','YYYY-MM-DD HH24:MI:SS'),(read_at IS NOT NULL)::text FROM neko_notifications WHERE tenant=$1 AND recipient=$2 AND ($3='' OR (created_at,event_id)<(SELECT created_at,event_id FROM neko_notifications WHERE tenant=$1 AND recipient=$2 AND event_id=$3)) ORDER BY created_at DESC,event_id DESC LIMIT 50",[tenant,recipient,before]))
            result~=Notification(r[0],r[1],r[2],r[3]=="true");
        return result;
    }
    long unread(string tenant,string recipient){
        return to!long(db.scopedQuery(tenant,"SELECT count(*) FROM neko_notifications WHERE tenant=$1 AND recipient=$2 AND read_at IS NULL",[tenant,recipient])[0][0]);
    }
    void markRead(string tenant,string recipient,string[] ids){
        db.transaction({foreach(id;ids) db.scopedQuery(tenant,"UPDATE neko_notifications SET read_at=now() WHERE tenant=$1 AND recipient=$2 AND event_id=$3 AND read_at IS NULL",[tenant,recipient,id]);});
    }
}
