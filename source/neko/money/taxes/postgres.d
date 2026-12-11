module neko.money.taxes.postgres;
import neko.money.taxes.model;
import neko.money.taxes.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
final class PostgresTaxes : TaxStore {
 private Postgres db;
 this(Postgres d){db=d;}
 TaxRate[] list(string tenant){TaxRate[] rows;foreach(r;db.scopedQuery(tenant,"SELECT code,starts,rate_bps FROM neko_tax_rates WHERE tenant=$1 ORDER BY code,starts",[tenant]))rows~=TaxRate(r[0],to!long(r[1]),to!long(r[2]));return rows;}
 bool create(string tenant,TaxRate rate){return db.scopedQuery(tenant,"INSERT INTO neko_tax_rates(tenant,code,starts,rate_bps) VALUES($1,$2,$3,$4) ON CONFLICT(tenant,code,starts) DO NOTHING RETURNING code",[tenant,rate.code,to!string(rate.starts),to!string(rate.bps)]).length==1;}
}
