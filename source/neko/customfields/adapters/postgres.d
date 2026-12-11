module neko.customfields.adapters.postgres;
import neko.customfields.application.ports;
import neko.customfields.domain.model;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresFields : FieldStore {
    private Postgres db;
    this(Postgres db){this.db=db;}
    FieldDefinition[] definitions(string tenant){FieldDefinition[] result;foreach(r;db.scopedQuery(tenant,"SELECT field_key,kind,label_de,label_en FROM neko_field_definitions WHERE tenant=$1 ORDER BY field_key",[tenant]))result~=FieldDefinition(r[0],r[1],r[2],r[3]);return result;}
    bool define(string tenant,FieldDefinition d){return db.scopedQuery(tenant,"INSERT INTO neko_field_definitions(tenant,field_key,kind,label_de,label_en) VALUES($1,$2,$3,$4,$5) ON CONFLICT(tenant,field_key) DO NOTHING RETURNING field_key",[tenant,d.key,d.kind,d.de,d.en]).length==1;}
    FieldValue[] values(string tenant,string partner,string organization){FieldValue[] result;foreach(r;db.scopedQuery(tenant,"SELECT v.field_key,v.kind,v.value,v.version FROM crm_custom_values v JOIN crm_customers c ON c.tenant=v.tenant AND c.id=v.partner WHERE v.tenant=$1 AND v.partner=$2 AND c.organization=$3 ORDER BY v.field_key",[tenant,partner,organization]))result~=FieldValue(r[0],r[1],r[2],to!long(r[3]));return result;}
    bool save(string tenant,string partner,string organization,FieldValue v){auto args=[tenant,partner,v.key,v.kind,v.value,organization];if(!v.revision)return db.scopedQuery(tenant,"INSERT INTO crm_custom_values(tenant,partner,field_key,kind,value) SELECT $1,$2,$3,$4,$5 FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$6 ON CONFLICT(tenant,partner,field_key) DO NOTHING RETURNING version",args).length==1;return db.scopedQuery(tenant,"UPDATE crm_custom_values SET value=$5,version=version+1 WHERE tenant=$1 AND partner=$2 AND field_key=$3 AND kind=$4 AND version=$7 AND EXISTS(SELECT 1 FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$6) RETURNING version",args~to!string(v.revision)).length==1;}
}
