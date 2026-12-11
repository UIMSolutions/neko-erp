module neko.pim.variants.postgres;
import neko.pim.variants.model;
import neko.pim.variants.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresVariants : VariantStore {
 private Postgres db;
 this(Postgres d){db=d;}
 Variant[] list(string tenant,string product,string organization){Variant[] result;foreach(r;db.scopedQuery(tenant,"SELECT v.id,v.product,v.sku,v.name,v.color,v.size,v.version FROM pim_variants v JOIN pim_products p ON p.tenant=v.tenant AND p.id=v.product WHERE v.tenant=$1 AND v.product=$2 AND p.organization=$3 ORDER BY v.sku",[tenant,product,organization]))result~=Variant(r[0],r[1],r[2],r[3],r[4],r[5],to!long(r[6]));return result;}
 bool save(string tenant,string organization,Variant v){if(v.revision==0)return db.scopedQuery(tenant,"INSERT INTO pim_variants(tenant,product,id,sku,name,color,size) SELECT $1,$2,$3,$4,$5,$6,$7 WHERE EXISTS(SELECT 1 FROM pim_products WHERE tenant=$1 AND id=$2 AND organization=$8) ON CONFLICT DO NOTHING RETURNING id",[tenant,v.product,v.id,v.sku,v.name,v.color,v.size,organization]).length==1;
 return db.scopedQuery(tenant,"UPDATE pim_variants SET name=$5,color=$6,size=$7,version=version+1 WHERE tenant=$1 AND product=$2 AND id=$3 AND sku=$4 AND version=$9 AND EXISTS(SELECT 1 FROM pim_products WHERE tenant=$1 AND id=$2 AND organization=$8) RETURNING id",[tenant,v.product,v.id,v.sku,v.name,v.color,v.size,organization,to!string(v.revision)]).length==1;}
}
