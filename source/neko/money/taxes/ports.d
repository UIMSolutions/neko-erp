module neko.money.taxes.ports;
import neko.money.taxes.model;
interface TaxStore { TaxRate[] list(string tenant); bool create(string tenant,TaxRate rate); }
