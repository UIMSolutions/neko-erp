module neko.pim.application.ports;
import neko.pim.domain.model;
import neko.authorization.domain.model : AccessFilter;
interface ProductStore {
 Product[] list(AccessFilter filter);
 Product create(string tenant, Product p, string actor, string correlation);
 bool update(string tenant, Product p, string actor, string correlation);
}
