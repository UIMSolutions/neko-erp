module neko.pim.prices.postgres;
import neko.pim.prices.model;
import neko.pim.prices.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresPrices : PriceStore {
 private Postgres db;
 this(Postgres d){db=d;}
 Price[] list(string tenant,string product,string organization){Price[] result;foreach(r;db.scopedQuery(tenant,"SELECT v.id,v.product,v.kind,v.currency,v.amount_minor,v.minimum,v.starts,v.ends,v.version FROM pim_prices v JOIN pim_products p ON p.tenant=v.tenant AND p.id=v.product WHERE v.tenant=$1 AND v.product=$2 AND p.organization=$3 ORDER BY v.kind,v.currency,v.minimum,v.starts,v.id",[tenant,product,organization]))result~=Price(r[0],r[1],r[2],r[3],to!long(r[4]),to!long(r[5]),to!long(r[6]),to!long(r[7]),to!long(r[8]));return result;}
 bool save(string tenant,string organization,Price v){
 auto args=[tenant,v.product,v.id,v.kind,v.currency,to!string(v.amountMinor),to!string(v.minimum),to!string(v.starts),to!string(v.ends),organization];
 if(v.revision==0)return db.scopedQuery(tenant,"INSERT INTO pim_prices(tenant,product,id,kind,currency,amount_minor,minimum,starts,ends) SELECT $1,$2,$3,$4,$5,$6,$7,$8,$9 WHERE EXISTS(SELECT 1 FROM pim_products WHERE tenant=$1 AND id=$2 AND organization=$10) ON CONFLICT DO NOTHING RETURNING id",args).length==1;
 return db.scopedQuery(tenant,"UPDATE pim_prices SET amount_minor=$6,ends=$9,version=version+1 WHERE tenant=$1 AND product=$2 AND id=$3 AND kind=$4 AND currency=$5 AND minimum=$7 AND starts=$8 AND version=$11 AND EXISTS(SELECT 1 FROM pim_products WHERE tenant=$1 AND id=$2 AND organization=$10) RETURNING id",args~to!string(v.revision)).length==1;}
}
