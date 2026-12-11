module neko.pim.suppliers.ports;
import neko.pim.suppliers.model;
interface SupplierStore {
 Supplier[] list(string tenant,string product,string organization);
 bool save(string tenant,string organization,string partnerOrganization,Supplier v);
}
