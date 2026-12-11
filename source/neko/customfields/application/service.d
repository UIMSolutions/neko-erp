module neko.customfields.application.service;
import neko.customfields.domain.model;
import neko.customfields.application.ports;
import neko.crm.application.service;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
final class FieldService {
    private FieldStore store; private CustomerService customers; private AuthorizationPort access; private ModuleAccess modules;
    this(FieldStore s,CustomerService c,AuthorizationPort a,ModuleAccess m){store=s;customers=c;access=a;modules=m;}
    private Resource authorize(string token,string partner,bool write){
        auto read=access.filter(token,"crm.customfields.read"), edit=access.filter(token,"crm.customfields.manage");
        foreach(c;customers.list(token)) if(c.id==partner){auto r=Resource(read.tenant,c.organization,c.id);if(read.allows(r)&&(!write||edit.allows(r)))return r;}
        throw new CustomerForbidden;
    }
    FieldDefinition[] definitions(string token,string partner){auto r=authorize(token,partner,false);return store.definitions(r.tenant);}
    // The HTTP adapter authenticates and requires tenant administrator for schema changes.
    void define(string tenant,FieldDefinition d){if(!modules.enabled(tenant,"crm"))throw new CustomerForbidden;d.validate();if(!store.define(tenant,d))throw new CustomerConflict;}
    FieldValue[] values(string token,string partner){auto r=authorize(token,partner,false);return store.values(r.tenant,r.id,r.organization);}
    FieldValue save(string token,string partner,FieldValue v){auto r=authorize(token,partner,true);bool found;foreach(d;store.definitions(r.tenant))if(d.key==v.key){v.kind=d.kind;found=true;break;}if(!found)throw new InvalidField;validateValue(v);if(!store.save(r.tenant,r.id,r.organization,v))throw new CustomerConflict;v.revision++;return v;}
}
