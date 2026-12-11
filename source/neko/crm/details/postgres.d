module neko.crm.details.postgres;
import neko.crm.details.model;
import neko.crm.details.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresDetails : DetailStore {
    private Postgres db;
    this(Postgres db){this.db=db;}
    PartnerDetail[] list(string tenant,string partner,string organization,string kind){
        PartnerDetail[] result;
        foreach(r;db.scopedQuery(tenant,"SELECT d.id,d.partner,d.kind,d.category,d.name,d.street,d.postal,d.city,d.country,d.email,d.phone,d.channel,d.version FROM crm_partner_details d JOIN crm_customers c ON c.tenant=d.tenant AND c.id=d.partner WHERE d.tenant=$1 AND d.partner=$2 AND c.organization=$3 AND d.kind=$4 ORDER BY d.id",[tenant,partner,organization,kind]))
            result~=PartnerDetail(r[0],r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9],r[10],r[11],to!long(r[12]));
        return result;
    }
    bool save(string tenant,string organization,PartnerDetail d,bool create){
        auto args=[tenant,d.partner,d.id,d.kind,d.category,d.name,d.street,d.postal,d.city,d.country,d.email,d.phone,d.channel,organization];
        if(create) return db.scopedQuery(tenant,"INSERT INTO crm_partner_details(tenant,partner,id,kind,category,name,street,postal,city,country,email,phone,channel) SELECT $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13 FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$14 RETURNING id",args).length==1;
        return db.scopedQuery(tenant,"UPDATE crm_partner_details SET category=$5,name=$6,street=$7,postal=$8,city=$9,country=$10,email=$11,phone=$12,channel=$13,version=version+1 WHERE tenant=$1 AND partner=$2 AND id=$3 AND kind=$4 AND version=$15 AND EXISTS(SELECT 1 FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$14) RETURNING id",args~to!string(d.revision)).length==1;
    }
}
