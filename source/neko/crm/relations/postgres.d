module neko.crm.relations.postgres;
import neko.crm.relations.model;
import neko.crm.relations.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresRelations : RelationStore {
    private Postgres db;
    this(Postgres db){this.db=db;}
    PartnerRelation[] list(string tenant,string partner,string organization,bool links){
        PartnerRelation[] result;
        auto sql=links?"SELECT d.partner,d.target,d.kind,CASE WHEN d.active THEN '1' ELSE '0' END,d.starts,d.ends,d.version FROM crm_partner_links d JOIN crm_customers c ON c.tenant=d.tenant AND c.id=d.partner WHERE d.tenant=$1 AND d.partner=$2 AND c.organization=$3 ORDER BY d.target,d.kind":"SELECT d.partner,'',d.role,CASE WHEN d.active THEN '1' ELSE '0' END,0,0,d.version FROM crm_partner_roles d JOIN crm_customers c ON c.tenant=d.tenant AND c.id=d.partner WHERE d.tenant=$1 AND d.partner=$2 AND c.organization=$3 ORDER BY d.role";
        foreach(r;db.scopedQuery(tenant,sql,[tenant,partner,organization])) result~=PartnerRelation(r[0],r[1],r[2],r[3]=="1",to!long(r[4]),to!long(r[5]),to!long(r[6]));
        return result;
    }
    bool save(string tenant,string organization,string targetOrganization,PartnerRelation d){
        auto args=[tenant,d.partner,d.kind,d.active?"true":"false",organization];
        if(!d.target.length){
            if(!d.revision) return db.scopedQuery(tenant,"INSERT INTO crm_partner_roles(tenant,partner,role,active) SELECT $1,$2,$3,CAST($4 AS BOOLEAN) FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$5 ON CONFLICT(tenant,partner,role) DO NOTHING RETURNING version",args).length==1;
            return db.scopedQuery(tenant,"UPDATE crm_partner_roles SET active=CAST($4 AS BOOLEAN),version=version+1 WHERE tenant=$1 AND partner=$2 AND role=$3 AND version=$6 AND EXISTS(SELECT 1 FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$5) RETURNING version",args~to!string(d.revision)).length==1;
        }
        args~= [d.target,targetOrganization,to!string(d.starts),to!string(d.ends)];
        if(!d.revision) return db.scopedQuery(tenant,"INSERT INTO crm_partner_links(tenant,partner,kind,active,target,starts,ends) SELECT $1,$2,$3,CAST($4 AS BOOLEAN),$6,CAST($8 AS BIGINT),CAST($9 AS BIGINT) FROM crm_customers c JOIN crm_customers t ON t.tenant=c.tenant WHERE c.tenant=$1 AND c.id=$2 AND c.organization=$5 AND t.id=$6 AND t.organization=$7 ON CONFLICT(tenant,partner,target,kind) DO NOTHING RETURNING version",args).length==1;
        return db.scopedQuery(tenant,"UPDATE crm_partner_links SET active=CAST($4 AS BOOLEAN),starts=CAST($8 AS BIGINT),ends=CAST($9 AS BIGINT),version=version+1 WHERE tenant=$1 AND partner=$2 AND kind=$3 AND target=$6 AND version=$10 AND EXISTS(SELECT 1 FROM crm_customers c JOIN crm_customers t ON t.tenant=c.tenant WHERE c.tenant=$1 AND c.id=$2 AND c.organization=$5 AND t.id=$6 AND t.organization=$7) RETURNING version",args~to!string(d.revision)).length==1;
    }
}
