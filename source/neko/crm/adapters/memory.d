module neko.crm.adapters.memory;
import neko.crm.domain.customer;
import neko.crm.application.ports;
import neko.crm.application.service;
import neko.authorization.domain.model;
import std.uuid : randomUUID;
final class MemoryCustomers : CustomerRepository {
    private Customer[][string] customers;
    override Customer save(string tenant, Customer customer, string actor="", string correlation="") {
        synchronized(this) {
            customers[tenant] ~= customer;
            return customer;
        }
    }
    override bool update(string tenant, Customer c, string actor, string correlation) {
        synchronized(this) {
            auto rows=tenant in customers;
            if(rows !is null) foreach(ref old; *rows) if(old.id==c.id && old.organization==c.organization && old.revision==c.revision) {
                old=Customer(c.id,c.name,c.organization,c.kind,c.role,c.revision+1,old.number,c.status); return true;
            }
            return false;
        }
    }
    override Customer[] list(AccessFilter filter) {
        synchronized(this) {
            Customer[] result;
            auto found = filter.tenant in customers;
            if (found !is null) foreach(c; *found)
                if(filter.allows(Resource(filter.tenant,c.organization,c.id))) result ~= c;
            return result;
        }
    }
}
final class UuidGenerator : IdGenerator {
    string next() { return randomUUID().toString(); }
}
unittest {
    CustomerRepository repo = new MemoryCustomers;
    auto c = Customer("1", "ACME", "sales");
    repo.save("a", c);
    assert(repo.list(AccessFilter("a","read",true,["sales"]))[0].id == c.id);
    assert(repo.list(AccessFilter("b","read",true,["sales"])).length == 0);
    c = Customer(c.id, "Updated ACME", c.organization, c.kind, c.role, c.revision, c.number, c.status);
    assert(repo.update("a", c, "actor", "correlation"));
    assert(!repo.update("a", c, "actor", "correlation"));
    assert(!repo.update("b", c, "actor", "correlation"));
    assert(repo.list(AccessFilter("a","read",true,["sales"]))[0].name == c.name);
    assert(repo.list(AccessFilter("a","read",true,["sales"]))[0].revision == c.revision + 1);
}
