module neko.crm.details.ports;
import neko.crm.details.model;
interface DetailStore {
    PartnerDetail[] list(string tenant,string partner,string organization,string kind);
    bool save(string tenant,string organization,PartnerDetail detail,bool create);
}
