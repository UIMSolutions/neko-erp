module neko.pim.prices.ports;
import neko.pim.prices.model;
interface PriceStore {
 Price[] list(string tenant,string product,string organization);
 bool save(string tenant,string organization,Price v);
}
