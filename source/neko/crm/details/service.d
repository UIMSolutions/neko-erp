module neko.crm.details.service;
import neko.crm.details.model;
import neko.crm.details.ports;
import neko.crm.application.service;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import std.uuid : randomUUID;
final class DetailService {
    private DetailStore store;
    private CustomerService customers;
    private AuthorizationPort access;
    this(DetailStore store,CustomerService customers,AuthorizationPort access){this.store=store;this.customers=customers;this.access=access;}
    private Resource authorize(string token,string partner,string kind,bool write){
        if(kind!="address"&&kind!="contact") throw new InvalidDetail;
        auto prefix=kind=="address"?"crm.addresses.":"crm.contacts.";
        auto read=access.filter(token,prefix~"read");
        auto edit=access.filter(token,prefix~"manage");
        foreach(c;customers.list(token)) if(c.id==partner){
            auto r=Resource(read.tenant,c.organization,c.id);
            if(read.allows(r)&&(!write||edit.allows(r))) return r;
        }
        throw new CustomerForbidden;
    }
    PartnerDetail[] list(string token,string partner,string kind){auto r=authorize(token,partner,kind,false);return store.list(r.tenant,r.id,r.organization,kind);}
    PartnerDetail save(string token,PartnerDetail d){
        auto r=authorize(token,d.partner,d.kind,true);
        bool create=!d.id.length;
        if(create){d.id=randomUUID().toString();d.revision=1;}
        d.validate();
        if(!store.save(r.tenant,r.organization,d,create)) throw new CustomerConflict;
        if(!create)d.revision++;
        return d;
    }
}
