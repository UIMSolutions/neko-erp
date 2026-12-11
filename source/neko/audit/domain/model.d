module neko.audit.domain.model;
struct AuditEvent {
    string tenant;
    string actor;
    string action;
    string phase;
    string outcome;
    string correlation;
    long timestamp;
    long sequence;
}
