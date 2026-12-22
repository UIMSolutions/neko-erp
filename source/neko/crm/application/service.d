module neko.crm.application.service;
import neko.crm.application.ports;
import neko.crm.domain.customer;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
class CustomerConflict : Exception { this() { super("version_conflict"); } }
class CustomerForbidden : Exception { this() { super("forbidden"); } }
final class CustomerService {
    private CustomerRepository repository;
    private IdGenerator ids;
    private AuthorizationPort access;
    private ModuleAccess modules;
    this(CustomerRepository repository, IdGenerator ids, AuthorizationPort access, ModuleAccess modules = null) {
        this.repository = repository; this.ids = ids; this.access = access; this.modules=modules is null ? new AlwaysEnabled : modules;
    }
    Customer create(string token, string name, string organization, string correlation="", string kind="organization", string role="customer") {
        auto filter = access.filter(token,"crm.customers.create");
        if (!modules.enabled(filter.tenant,"crm") || !filter.allows(Resource(filter.tenant,organization))) throw new CustomerForbidden;
        auto customer = Customer(ids.next(), name, organization, kind, role);
        return repository.save(filter.tenant, customer, filter.actor, correlation);
    }
    Customer update(string token, string id, string name, string kind, string role, long revision, string correlation, string status="") {
        auto filter=access.filter(token,"crm.customers.update");
        if(!filter.granted || !filter.tenant.length || !modules.enabled(filter.tenant,"crm")) throw new CustomerForbidden;
        // Require visibility as well as a matching write scope. Organization is immutable here.
        if (!id.length) throw new CustomerForbidden;
        auto requestedId = CustomerId.fromValue(id);
        foreach(c;list(token)) if(c.typedId==requestedId && filter.allows(Resource(filter.tenant,c.organization,id))) {
            if(revision!=c.revision) throw new CustomerConflict;
            if(revision==long.max) throw new CustomerConflict;
            auto nextStatus=status.length ? status : c.status;
            if(nextStatus!=c.status && !validTransition(c.status,nextStatus)) throw new InvalidCustomer("invalid_transition");
            if(c.status=="archived" && (name!=c.name || kind!=c.kind || role!=c.role)) throw new InvalidCustomer("archived_read_only");
            auto proposed=Customer(id,name,c.organization,kind,role,revision,c.number,nextStatus);
            if(!repository.update(filter.tenant,proposed,filter.actor,correlation)) throw new CustomerConflict;
            return Customer(id,name,c.organization,kind,role,revision+1,c.number,nextStatus);
        }
        throw new CustomerForbidden;
    }
    Customer[] list(string token) {
        auto filter = access.filter(token,"crm.customers.read");
        if (!modules.enabled(filter.tenant,"crm") || !filter.granted || !filter.tenant.length) throw new CustomerForbidden;
        Customer[] result;
        foreach (c; repository.list(filter))
            if (filter.allows(Resource(filter.tenant,c.organization,c.id))) result ~= c;
        return result;
    }
}
