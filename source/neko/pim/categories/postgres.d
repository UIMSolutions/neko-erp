module neko.pim.categories.postgres;
import neko.pim.categories.model;
import neko.pim.categories.ports;
import neko.persistence.adapters.postgres;
final class PostgresCategories : CategoryStore {
 private Postgres db;
 this(Postgres d){db=d;}
 Category[] list(string tenant){Category[] result;foreach(r;db.scopedQuery(tenant,"SELECT id,coalesce(parent,''),label_de,label_en FROM pim_categories WHERE tenant=$1 ORDER BY label_de,id",[tenant]))result~=Category(r[0],r[1],r[2],r[3]);return result;}
 bool create(string tenant,Category c){return db.scopedQuery(tenant,"INSERT INTO pim_categories(tenant,id,parent,label_de,label_en) SELECT $1,$2,NULLIF($3,''),$4,$5 WHERE $3='' OR EXISTS(SELECT 1 FROM pim_categories WHERE tenant=$1 AND id=$3) RETURNING id",[tenant,c.id,c.parent,c.de,c.en]).length==1;}
 string[] assigned(string tenant,string product,string organization){string[] result;foreach(r;db.scopedQuery(tenant,"SELECT a.category FROM pim_product_categories a JOIN pim_products p ON p.tenant=a.tenant AND p.id=a.product WHERE a.tenant=$1 AND a.product=$2 AND p.organization=$3 ORDER BY a.category",[tenant,product,organization]))result~=r[0];return result;}
 bool assign(string tenant,string product,string organization,string category){auto inserted=db.scopedQuery(tenant,"INSERT INTO pim_product_categories(tenant,product,category) SELECT $1,$2,$4 WHERE EXISTS(SELECT 1 FROM pim_products WHERE tenant=$1 AND id=$2 AND organization=$3) AND EXISTS(SELECT 1 FROM pim_categories WHERE tenant=$1 AND id=$4) ON CONFLICT(tenant,product,category) DO NOTHING RETURNING category",[tenant,product,organization,category]).length==1; if(inserted)return true; import std.algorithm : canFind; return assigned(tenant,product,organization).canFind(category);}
}
