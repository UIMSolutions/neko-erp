module neko.pim.adapters.postgres;
import neko.pim.domain.model;
import neko.pim.application.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import std.conv : to;
import std.datetime : Clock;
import std.exception : enforce;
import std.algorithm : canFind;
final class PostgresProducts : ProductStore {
 private Postgres db; private PostgresNumberRange numbers;
 this(Postgres d){db=d;numbers=new PostgresNumberRange(d);}
 Product[] list(AccessFilter f){Product[] result;if(!f.granted||!f.tenant.length)return result;foreach(org;f.organizations)if(!f.deniedOrganizations.canFind(org))foreach(row;db.scopedQuery(f.tenant,"SELECT id,number,name,organization,kind,unit,version,status FROM pim_products WHERE tenant=$1 AND organization=$2 ORDER BY number",[f.tenant,org])){auto p=Product(row[0],row[1],row[2],row[3],row[4],row[5],to!long(row[6]),row[7]);if(f.allows(Resource(f.tenant,p.organization,p.id)))result~=p;}return result;}
 private void audit(string tenant,string actor,string action,string correlation){db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,action,"business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);}
 Product create(string tenant,Product p,string actor,string correlation){enforce(tenant.length&&actor.length&&correlation.length);db.transaction({p.number="ART-"~to!string(numbers.next(tenant,"product"));db.scopedQuery(tenant,"INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,p.id,p.number,p.name,p.organization,p.kind,p.unit]);audit(tenant,actor,"pim.product.created",correlation);});return p;}
 bool update(string tenant,Product p,string actor,string correlation){enforce(tenant.length&&actor.length&&correlation.length);bool changed;db.transaction({changed=db.scopedQuery(tenant,"UPDATE pim_products SET name=$4,kind=$5,unit=$6,status=$8,version=version+1 WHERE tenant=$1 AND id=$2 AND organization=$3 AND version=$7 AND unit=$6 RETURNING version",[tenant,p.id,p.organization,p.name,p.kind,p.unit,to!string(p.revision),p.status]).length==1;if(changed)audit(tenant,actor,"pim.product.updated",correlation);});return changed;}
}
