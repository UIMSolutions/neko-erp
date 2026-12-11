module neko.crm.finance.ports;
import neko.crm.finance.model;
interface FinanceStore {
    FinancialDetail[] list(string tenant,string partner,string organization,string kind);
    bool save(string tenant,string organization,FinancialDetail d,string actor,string correlation);
}
