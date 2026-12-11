module neko.crm.finance.service;
import neko.crm.finance.model;
import neko.crm.finance.ports;
import neko.crm.application.service;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import std.uuid : randomUUID;
final class FinanceService {
    private FinanceStore store;
    private CustomerService customers;
    private AuthorizationPort access;
    this(FinanceStore store,CustomerService customers,AuthorizationPort access){this.store=store;this.customers=customers;this.access=access;}
    private Resource authorize(string token,string partner,string kind,bool write){
        if(kind!="bank"&&kind!="tax"&&kind!="terms") throw new InvalidFinance;
        auto prefix="crm.finance."~kind~".";
        auto read=access.filter(token,prefix~"read");
        auto edit=access.filter(token,prefix~"manage");
        foreach(c;customers.list(token)) if(c.id==partner){
            auto r=Resource(read.tenant,c.organization,c.id);
            if(read.allows(r)&&(!write||edit.allows(r))) return r;
        }
        throw new CustomerForbidden;
    }
    FinancialDetail[] list(string token,string partner,string kind){auto r=authorize(token,partner,kind,false);return store.list(r.tenant,r.id,r.organization,kind);}
    FinancialDetail save(string token,FinancialDetail d,string actor,string correlation){
        d.validate();auto r=authorize(token,d.partner,d.kind,true);
        if(!d.revision){if(d.id.length) throw new InvalidFinance;d.id=randomUUID().toString();}
        else if(!d.id.length) throw new InvalidFinance;
        if(!store.save(r.tenant,r.organization,d,actor,correlation)) throw new CustomerConflict;
        d.revision++;return d;
    }
}
