module neko.pim.suppliers.postgres;
import neko.pim.suppliers.model;
import neko.pim.suppliers.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresSuppliers : SupplierStore {
 private Postgres db;
 this(Postgres d){db=d;}
 Supplier[] list(string tenant,string product,string organization){Supplier[] result;foreach(r;db.scopedQuery(tenant,"SELECT v.id,v.product,v.partner,v.sku,v.lead_days,v.minimum,v.version FROM pim_suppliers v JOIN pim_products p ON p.tenant=v.tenant AND p.id=v.product WHERE v.tenant=$1 AND v.product=$2 AND p.organization=$3 ORDER BY v.id",[tenant,product,organization]))result~=Supplier(r[0],r[1],r[2],r[3],to!long(r[4]),to!long(r[5]),to!long(r[6]));return result;}
 bool save(string tenant,string organization,string partnerOrganization,Supplier v){
 auto args=[tenant,v.product,v.id,v.partner,v.sku,to!string(v.leadDays),to!string(v.minimum),organization,partnerOrganization];
 if(v.revision==0)return db.scopedQuery(tenant,"INSERT INTO pim_suppliers(tenant,product,id,partner,sku,lead_days,minimum) SELECT $1,$2,$3,$4,$5,$6,$7 WHERE EXISTS(SELECT 1 FROM pim_products WHERE tenant=$1 AND id=$2 AND organization=$8) AND EXISTS(SELECT 1 FROM crm_customers WHERE tenant=$1 AND id=$4 AND organization=$9 AND status='active' AND partner_role IN ('supplier','both')) ON CONFLICT DO NOTHING RETURNING id",args).length==1;
 return db.scopedQuery(tenant,"UPDATE pim_suppliers SET sku=$5,lead_days=$6,minimum=$7,version=version+1 WHERE tenant=$1 AND product=$2 AND id=$3 AND partner=$4 AND version=$10 AND EXISTS(SELECT 1 FROM pim_products WHERE tenant=$1 AND id=$2 AND organization=$8) AND EXISTS(SELECT 1 FROM crm_customers WHERE tenant=$1 AND id=$4 AND organization=$9 AND status='active' AND partner_role IN ('supplier','both')) RETURNING id",args~to!string(v.revision)).length==1;}
}
