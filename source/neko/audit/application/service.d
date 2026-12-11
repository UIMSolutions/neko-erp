module neko.audit.application.service;
import neko.audit.application.ports;
import neko.audit.domain.model;
import std.datetime : Clock;
import std.exception : enforce;
final class AuditService {
    private AuditStore store;
    this(AuditStore store) { this.store=store; }
    void record(string tenant,string actor,string action,string phase,string outcome,string correlation) {
        enforce(tenant.length && actor.length && action.length && correlation.length,"invalid_audit_event");
        store.append(AuditEvent(tenant,actor,action,phase,outcome,correlation,Clock.currTime.toUnixTime()));
    }
    AuditEvent[] list(string tenant,long before=0,uint limit=100) {
        enforce(tenant.length && before>=0 && limit>0 && limit<=200,"invalid_audit_query");
        return store.list(tenant,before,limit);
    }
}
