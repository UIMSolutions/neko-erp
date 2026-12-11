module neko.notifications.application.service;
import neko.notifications.application.ports;
import neko.notifications.domain.model;
import neko.events.application.ports;
import neko.events.domain.model;
import std.json : parseJSON;
import std.exception : enforce;
final class NotificationService {
    private NotificationStore store;
    this(NotificationStore store){this.store=store;}
    Notification[] list(string tenant,string user,string before=""){enforce(tenant.length && user.length && before.length<=64);return store.list(tenant,user,before);}
    long unread(string tenant,string user){enforce(tenant.length && user.length);return store.unread(tenant,user);}
    void markRead(string tenant,string user,string[] ids){
        enforce(tenant.length && user.length && ids.length<=50,"invalid_read_request");
        foreach(id;ids) enforce(id.length && id.length<=64,"invalid_id");
        store.markRead(tenant,user,ids);
    }
}
// No CRM name, ID, or organization exposed in the notification. Historical self-action acknowledgement only.
final class CustomerCreatedNotification : EventHandler {
    private NotificationStore store;
    this(NotificationStore store){this.store=store;}
    void handle(IntegrationEvent event){
        enforce(event.eventType=="crm.customer.created.v1","unexpected_event");
        auto j=parseJSON(event.payload);
        if(("actor" in j.object) is null) return; // RC3 historical event
        auto actor=j["actor"].str;
        enforce(actor.length && actor.length<=64,"invalid_recipient");
        store.append(event.tenant,actor,event.id,"customer_created");
    }
}
