module neko.crm.relations.ports;
import neko.crm.relations.model;
interface RelationStore {
    PartnerRelation[] list(string tenant,string partner,string organization,bool links);
    bool save(string tenant,string organization,string targetOrganization,PartnerRelation value);
}
