module neko.crm.relations.service;
import neko.crm.relations.model;
import neko.crm.relations.ports;
import neko.crm.application.service;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
final class RelationService {
    private RelationStore store;
    private CustomerService customers;
    private AuthorizationPort access;
    this(RelationStore store,CustomerService customers,AuthorizationPort access){this.store=store;this.customers=customers;this.access=access;}
    private Resource[string] allowed(string token,bool links,bool write){
        auto prefix=links?"crm.partnerlinks.":"crm.partnerroles.";
        auto read=access.filter(token,prefix~"read");
        auto edit=access.filter(token,prefix~"manage");
        Resource[string] result;
        foreach(c;customers.list(token)){
            auto r=Resource(read.tenant,c.organization,c.id);
            if(read.allows(r)&&(!write||edit.allows(r))) result[c.id]=r;
        }
        return result;
    }
    PartnerRelation[] list(string token,string partner,bool links){
        auto visible=allowed(token,links,false);
        auto p=partner in visible;
        if(p is null) throw new CustomerForbidden;
        PartnerRelation[] result;
        foreach(d;store.list(p.tenant,partner,p.organization,links)) if(!links || (d.target in visible) !is null) result~=d;
        return result;
    }
    PartnerRelation save(string token,PartnerRelation d){
        d.validate();
        auto visible=allowed(token,d.target.length!=0,true);
        auto p=d.partner in visible;
        if(p is null) throw new CustomerForbidden;
        string targetOrg;
        if(d.target.length){auto q=d.target in visible;if(q is null) throw new CustomerForbidden;targetOrg=q.organization;}
        if(!store.save(p.tenant,p.organization,targetOrg,d)) throw new CustomerConflict;
        d.revision++;
        return d;
    }
}
