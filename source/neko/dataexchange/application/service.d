module neko.dataexchange.application.service;
import neko.dataexchange.domain.csv;
import neko.crm.application.service;
import neko.crm.domain.customer;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import std.string : strip, toLower;

struct RowResult { size_t row; string status; string id; }
final class ExchangeService {
    private CustomerService customers; private AuthorizationPort access; private ModuleAccess modules;
    this(CustomerService customers,AuthorizationPort access,ModuleAccess modules){this.customers=customers;this.access=access;this.modules=modules;}
    private AccessFilter check(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"crm"))throw new CustomerForbidden;return f;}
    string exportCsv(string token){
        auto f=check(token,"crm.exchange.export");string result="name,organization,kind,role\r\n";
        foreach(c;customers.list(token))if(f.allows(Resource(f.tenant,c.organization,c.id))){result~=csvCell(c.name)~","~csvCell(c.organization)~","~csvCell(c.kind)~","~csvCell(c.role)~"\r\n";if(result.length>1048576)throw new InvalidCsv;}
        return result;
    }
    RowResult[] importCsv(string token,string input,bool dryRun,string correlation){
        auto f=check(token,"crm.exchange.import");auto create=check(token,"crm.customers.create");
        auto rows=parseCsv(input);if(rows.length<2||rows[0]!=["name","organization","kind","role"])throw new InvalidCsv;
        // Duplicate check is advisory and sees only records authorized for reading.
        auto existing=customers.list(token); bool[string] seen; RowResult[] results; Customer[] candidates;
        foreach(i,row;rows[1..$]){
            RowResult r=RowResult(i+2,"ready","");Customer c;
            if(row.length!=4)r.status="invalid_row";
            else try{c=Customer("preview",row[0],row[1],row[2],row[3]);if(!f.allows(Resource(f.tenant,c.organization))||!create.allows(Resource(create.tenant,c.organization)))r.status="forbidden";
                else {auto key=c.organization~"\0"~c.name.toLower; if(key in seen)r.status="duplicate";foreach(old;existing)if(old.organization==c.organization&&old.name.toLower==c.name.toLower)r.status="duplicate";seen[key]=true;}
            }catch(InvalidCustomer){r.status="invalid_row";}
            results~=r;candidates~=c;
        }
        if(dryRun)return results;
        foreach(r;results)if(r.status!="ready")return results;
        // Explicit per-row commits. Stop on first failure; never retry an uncertain commit.
        foreach(i,ref r;results){auto c=candidates[i];try{auto saved=customers.create(token,c.name,c.organization,correlation,c.kind,c.role);r.status="created";r.id=saved.id;}catch(Exception){r.status="failed_or_unknown";foreach(ref rest;results[i+1..$])rest.status="not_attempted";break;}}
        return results;
    }
}
