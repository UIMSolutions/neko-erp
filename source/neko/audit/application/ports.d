module neko.audit.application.ports;
import neko.audit.domain.model;
interface AuditStore {
    void append(AuditEvent event);
    AuditEvent[] list(string tenant, long before, uint limit);
}
