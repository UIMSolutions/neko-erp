module neko.purchase.reporting.ports;
import neko.purchase.reporting.model;
import neko.authorization.domain.model;
interface PurchaseReportStore { PurchaseReportRow[] rows(AccessFilter report,AccessFilter orders,AccessFilter demand,AccessFilter rfq,AccessFilter quotes,AccessFilter receipts); }
