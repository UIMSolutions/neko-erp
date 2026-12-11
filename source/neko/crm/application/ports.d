module neko.crm.application.ports;
import neko.crm.domain.customer;
import neko.authorization.domain.model : AccessFilter;
interface CustomerRepository {
    Customer save(string tenant, Customer customer, string actor="", string correlation="");
    bool update(string tenant, Customer customer, string actor, string correlation);
    Customer[] list(AccessFilter filter);
}
interface IdGenerator { string next(); }
