module neko.customfields.application.ports;
import neko.customfields.domain.model;
interface FieldStore {
    FieldDefinition[] definitions(string tenant);
    bool define(string tenant,FieldDefinition d);
    FieldValue[] values(string tenant,string partner,string organization);
    bool save(string tenant,string partner,string organization,FieldValue v);
}
