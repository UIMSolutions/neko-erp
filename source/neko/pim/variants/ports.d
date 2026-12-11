module neko.pim.variants.ports;
import neko.pim.variants.model;
interface VariantStore {
 Variant[] list(string tenant,string product,string organization);
 bool save(string tenant,string organization,Variant v);
}
