module neko.pim.categories.ports;
import neko.pim.categories.model;
interface CategoryStore {
 Category[] list(string tenant);
 bool create(string tenant,Category c);
 string[] assigned(string tenant,string product,string organization);
 bool assign(string tenant,string product,string organization,string category);
}
