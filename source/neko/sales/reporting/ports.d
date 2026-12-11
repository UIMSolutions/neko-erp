module neko.sales.reporting.ports;
import neko.sales.reporting.model;
import neko.authorization.domain.model;
interface ReportStore { ReportRow[] rows(AccessFilter report,AccessFilter orders,AccessFilter quotes,AccessFilter deliveries); }
