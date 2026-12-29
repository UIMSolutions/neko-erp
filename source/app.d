import neko.fleet.service;
import neko.fleet.postgres;
import neko.fleet.http;
import neko.files.model : RetentionYears;
import neko.files.ports : MalwareScanner;
import neko.files.service;
import neko.files.filesystem;
import neko.files.clamd;
import neko.files.postgres;
import neko.files.http;
import neko.masterusage.service;
import neko.masterusage.postgres;
import neko.masterusage.http;
import neko.inventory.service;
import neko.inventory.postgres;
import neko.inventory.receiptconsumer;
import neko.inventory.shipmentconsumer;
import neko.inventory.http;
import neko.purchase.reporting.service;
import neko.purchase.reporting.postgres;
import neko.purchase.reporting.http;
import neko.purchase.receipts.service;
import neko.purchase.receipts.postgres;
import neko.purchase.receipts.http;
import neko.purchase.supplierquotes.service;
import neko.purchase.supplierquotes.postgres;
import neko.purchase.supplierquotes.http;
import neko.purchase.rfq.service;
import neko.purchase.rfq.postgres;
import neko.purchase.rfq.http;
import neko.purchase.requisitions.service;
import neko.purchase.requisitions.postgres;
import neko.purchase.requisitions.http;
import neko.purchase.application.service;
import neko.purchase.adapters.postgres;
import neko.purchase.adapters.http;
import neko.sales.reporting.service;
import neko.sales.reporting.postgres;
import neko.sales.reporting.http;
import neko.sales.deliveries.service;
import neko.sales.deliveries.postgres;
import neko.sales.deliveries.http;
import neko.sales.application.service;
import neko.sales.adapters.postgres;
import neko.sales.adapters.http;
import neko.sales.quotations.service;
import neko.sales.quotations.postgres;
import neko.sales.quotations.http;
import neko.pim.prices.service;
import neko.pim.prices.postgres;
import neko.pim.prices.http;
import neko.pim.suppliers.service;
import neko.pim.suppliers.postgres;
import neko.pim.suppliers.http;
import neko.pim.variants.service;
import neko.pim.variants.postgres;
import neko.pim.variants.http;
import neko.units.application.service;
import neko.units.adapters.http;
import neko.money.application.service;
import neko.money.adapters.http;
import neko.money.taxes.service;
import neko.money.taxes.postgres;
import neko.money.taxes.http;
import neko.pim.categories.service;
import neko.pim.categories.postgres;
import neko.pim.categories.http;
import neko.pim.application.service;
import neko.pim.adapters.postgres;
import neko.pim.adapters.http;
import neko.dataexchange.application.service;
import neko.dataexchange.adapters.http;
import neko.customfields.application.service;
import neko.customfields.adapters.postgres;
import neko.customfields.adapters.http;
import neko.crm.finance.service;
import neko.crm.finance.postgres;
import neko.crm.finance.http;
import neko.crm.relations.service;
import neko.crm.relations.postgres;
import neko.crm.relations.http;
import neko.crm.marketing.service;
import neko.crm.marketing.postgres;
import neko.crm.marketing.http;
import neko.crm.details.service;
import neko.crm.details.postgres;
import neko.crm.details.http;
import neko.platform.contributions;
import neko.preferences.application.service;
import neko.preferences.adapters.postgres;
import neko.preferences.adapters.http;
import neko.notifications.adapters.postgres;
import neko.notifications.adapters.http;
import neko.notifications.application.service;
import vibe.core.core : setTimer, Timer;
import core.time : seconds, hours;
import std.stdio : stderr;
import neko.platform.adapters.contributionhttp;
import neko.events.application.bus;
import neko.events.adapters.postgres;
import neko.platform.moduleaccess;
import neko.platform.adapters.modulepostgres;
import neko.persistence.adapters.postgres;
import neko.iam.adapters.postgres;
import neko.crm.adapters.postgres;
import neko.audit.adapters.postgres;
import neko.iam.application.ports : IdentityStore;
import neko.crm.application.ports : CustomerRepository;
import neko.audit.application.ports : AuditStore;
import vibe.vibe;
import neko.audit.application.service;
import neko.audit.adapters.sqlite;
import neko.audit.adapters.http;
import neko.platform.modules;
import neko.crm.application.service;
import neko.crm.adapters.memory;
import neko.authorization.adapters.identity;
import neko.crm.adapters.sqlite;
import neko.crm.adapters.http;
import neko.iam.application.service;
import neko.iam.adapters.sqlite;
import neko.iam.adapters.crypto;
import neko.iam.adapters.http;
import std.process : environment;
import std.conv : to;
import neko.platform.adapters.securityheaders;
import neko.iam.application.recovery : recoverSystemAdmin;
import neko.iam.adapters.recoverypostgres : PostgresSystemAdminRecovery;
import std.stdio : stdin, writeln;
import std.exception : enforce;
private long positive(string name,long fallback,long maximum) {
    auto value=to!long(environment.get(name,to!string(fallback)));
    enforce(value>=1 && value<=maximum,"invalid_setting_"~name);
    return value;
}
void main(string[] args) {
    if(args.length > 1) {
        enforce(args.length == 2 && args[1] == "reset-system-admin", "unknown_command");
        // Offline command: input exclusively via stdin; never bootstrap or serve HTTP.
        auto recoveryDsn = environment.get("NEKO_PG_DSN", "");
        enforce(recoveryDsn.length != 0, "postgres_required");
        auto recoveryDb = new Postgres(recoveryDsn, 1);
        scope(exit) recoveryDb.close();
        recoveryDb.checkSchema();
        auto password = stdin.readln();
        if(password.length && password[$-1] == '\n') password = password[0..$-1];
        if(password.length && password[$-1] == '\r') password = password[0..$-1];
        recoverSystemAdmin(new PostgresSystemAdminRecovery(recoveryDb), new ArgonCredentials, password.idup);
        writeln("System administrator password reset; restart all ERP instances before login.");
        return;
    }
    auto dsn=environment.get("NEKO_PG_DSN", "");
    auto path=environment.get("NEKO_DB", "neko.sqlite3");
    Postgres pg;
    scope(exit) if(pg !is null) pg.close();
    IdentityStore identityStore;
    AuditStore auditStore;
    CustomerRepository customerStore;
    ModuleAccess moduleAccess=new AlwaysEnabled;
    PostgresEvents events;
    NotificationService notifications;
    PreferenceService preferences;
    Postgres workerDb;
    scope(exit) if(workerDb !is null) workerDb.close();
    if(dsn.length) {
        auto migrationDsn=environment.get("NEKO_PG_MIGRATION_DSN", "");
        if(migrationDsn.length) {
            auto migrator=new Postgres(migrationDsn);
            scope(exit) migrator.close();
            migrator.migrate();
        }
        pg=new Postgres(dsn,to!size_t(environment.get("NEKO_PG_POOL_SIZE","4")));
        if(environment.get("NEKO_PG_SKIP_MIGRATIONS", "0")=="1" || migrationDsn.length) pg.checkSchema();
        else pg.migrate();
        identityStore=new PostgresIdentity(pg);
        auditStore=new PostgresAudit(pg);
        auto bus=new EventBus;
        bus.subscribe("sales.delivery.created.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.receipt.created.v1",new ReceiptHandler(pg));
        bus.subscribe("inventory.warehouse.created.v1",new ReceiptHandler(pg));
        bus.subscribe("inventory.location.created.v1",new ReceiptHandler(pg));
        bus.subscribe("inventory.movement.posted.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.receipt.posted.v1",new InventoryReceiptConsumer(pg));
        bus.subscribe("sales.delivery.shipped.v1",new InventoryShipmentConsumer(pg));
        bus.subscribe("purchase.receipt.posted.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.receipt.cancelled.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.delivery.released.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.delivery.shipped.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.delivery.cancelled.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.order.created.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.order.created.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.order.released.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.order.cancelled.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.requisition.created.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.requisition.submitted.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.requisition.approved.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.requisition.rejected.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.requisition.cancelled.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.requisition.converted.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.rfq.created.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.supplierquote.created.v1",new ReceiptHandler(pg));
        bus.subscribe("purchase.supplierquote.awarded.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.quotation.created.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.quotation.released.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.quotation.rejected.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.quotation.converted.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.order.released.v1",new ReceiptHandler(pg));
        bus.subscribe("sales.order.cancelled.v1",new ReceiptHandler(pg));
        bus.subscribe("crm.customer.created.v1",new ReceiptHandler(pg));
        auto notificationStore=new PostgresNotifications(pg);
        notifications=new NotificationService(notificationStore);
        preferences=new PreferenceService(new PostgresPreferences(pg));
        bus.subscribe("crm.customer.created.v1",new CustomerCreatedNotification(notificationStore));
        events=new PostgresEvents(pg,bus);
        moduleAccess=new PostgresModuleAccess(pg);
        customerStore=new PostgresCustomers(pg,events);
    } else {
        identityStore=new SqliteIdentity(path);
        auditStore=new SqliteAudit(path);
        customerStore=new SqliteCustomers(path);
    }
    auto iam=new IdentityService(identityStore,new ArgonCredentials,environment.get("NEKO_ADMIN_PASSWORD", ""));
    auto audit=new AuditService(auditStore);
    auto registry = new ModuleRegistry;
    auto catalog = new ContributionCatalog(import("modules.json"), registry);
    auto customers = new CustomerService(customerStore, new UuidGenerator, new IdentityAuthorization(iam),moduleAccess);
    auto router = new URLRouter;
    ProductService products;
    if(pg !is null) products=new ProductService(new PostgresProducts(pg),new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerProducts(router,iam,audit,products);
    MasterUsageService masterUsage;
    if(pg !is null) masterUsage=new MasterUsageService(new PostgresMasterUsage(pg),customers,products);
    registerMasterUsage(router,iam,audit,masterUsage);
    CategoryService categories;
    if(pg !is null) categories=new CategoryService(new PostgresCategories(pg),products,new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerCategories(router,iam,audit,categories);
    VariantService variants;
    if(pg !is null) variants=new VariantService(new PostgresVariants(pg),products,new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerVariants(router,iam,audit,variants);
    SupplierService suppliers;
    if(pg !is null) suppliers=new SupplierService(new PostgresSuppliers(pg),products,new IdentityAuthorization(iam),moduleAccess,new UuidGenerator,customers);
    registerSuppliers(router,iam,audit,suppliers);
    PriceService prices;
    if(pg !is null) prices=new PriceService(new PostgresPrices(pg),products,new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerPrices(router,iam,audit,prices);
    OrderService orders;
    if(pg !is null) orders=new OrderService(new PostgresOrders(pg,events),new IdentityAuthorization(iam),moduleAccess,customers,products,prices,new UuidGenerator);
    registerOrders(router,iam,audit,orders);
    PurchaseService purchase;
    if(pg !is null) purchase=new PurchaseService(new PostgresPurchase(pg,events),new IdentityAuthorization(iam),moduleAccess,customers,products,suppliers,prices,new UuidGenerator);
    registerPurchase(router,iam,audit,purchase);
    RequisitionService requisitions;
    if(pg !is null) requisitions=new RequisitionService(new PostgresRequisitions(pg,events),new IdentityAuthorization(iam),moduleAccess,products,new UuidGenerator);
    registerRequisitions(router,iam,audit,requisitions);
    RfqService rfqs;
    if(pg !is null) rfqs=new RfqService(new PostgresRfqs(pg,events),new IdentityAuthorization(iam),moduleAccess,customers,new UuidGenerator);
    registerRfqs(router,iam,audit,rfqs);
    SupplierQuoteService supplierQuotes;
    if(pg !is null) supplierQuotes=new SupplierQuoteService(new PostgresSupplierQuotes(pg,events),new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerSupplierQuotes(router,iam,audit,supplierQuotes);
    DeliveryService deliveries;
    if(pg !is null) deliveries=new DeliveryService(new PostgresDeliveries(pg,events),new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerDeliveries(router,iam,audit,deliveries);
    GoodsReceiptService receipts;
    if(pg !is null) receipts=new GoodsReceiptService(new PostgresReceipts(pg,events),new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerReceipts(router,iam,audit,receipts);
    ReportService reports;
    if(pg !is null) reports=new ReportService(new PostgresReports(pg),new IdentityAuthorization(iam),moduleAccess);
    registerReports(router,iam,audit,reports);
    PurchaseReportService purchaseReports;
    if(pg !is null) purchaseReports=new PurchaseReportService(new PostgresPurchaseReports(pg),new IdentityAuthorization(iam),moduleAccess);
    registerPurchaseReports(router,iam,audit,purchaseReports);
    InventoryService inventory;
    if(pg !is null) inventory=new InventoryService(new PostgresInventory(pg,events),new IdentityAuthorization(iam),moduleAccess,new UuidGenerator);
    registerInventory(router,iam,audit,inventory);
    QuotationService quotations;
    if(pg !is null) quotations=new QuotationService(new PostgresQuotations(pg,events),new IdentityAuthorization(iam),moduleAccess,customers,products,prices,new UuidGenerator);
    registerQuotations(router,iam,audit,quotations);
    TaxService taxes;
    if(pg !is null) taxes=new TaxService(new PostgresTaxes(pg),new IdentityAuthorization(iam),moduleAccess);
    registerTaxes(router,iam,audit,taxes);
    registerCalculation(router,iam,audit,new CalculationService(new IdentityAuthorization(iam),moduleAccess));
    registerUnits(router,iam,audit,new UnitService(new IdentityAuthorization(iam),moduleAccess));
    DetailService details;
    if(pg !is null) details=new DetailService(new PostgresDetails(pg),customers,new IdentityAuthorization(iam));
    registerDetails(router,iam,audit,details);
    MarketingService marketing;
    if (pg !is null) marketing = new MarketingService(new PostgresMarketing(pg), customers, new IdentityAuthorization(iam), moduleAccess);
    registerMarketing(router, iam, audit, marketing);
    FleetService fleet;
    if (pg !is null) fleet = new FleetService(new PostgresFleet(pg), new IdentityAuthorization(iam), moduleAccess);
    registerFleet(router, iam, audit, fleet);
    RelationService relations;
    if(pg !is null) relations=new RelationService(new PostgresRelations(pg),customers,new IdentityAuthorization(iam));
    registerPartnerRelations(router,iam,audit,relations);
    FinanceService finance;
    if(pg !is null) finance=new FinanceService(new PostgresFinance(pg),customers,new IdentityAuthorization(iam));
    registerFinance(router,iam,audit,finance);
    FieldService fields;
    if(pg !is null) fields=new FieldService(new PostgresFields(pg),customers,new IdentityAuthorization(iam),moduleAccess);
    registerFields(router,iam,audit,fields);
    registerExchange(router,iam,audit,new ExchangeService(customers,new IdentityAuthorization(iam),moduleAccess));
    FileSettings fileSettings;
    fileSettings.maxBytes=positive("NEKO_FILES_MAX_MB",25,1024)<<20;
    fileSettings.quotaBytes=positive("NEKO_FILES_QUOTA_MB",10240,1<<30)<<20;
    fileSettings.restoreDays=cast(int)positive("NEKO_FILES_RESTORE_DAYS",30,3650);
    fileSettings.correctionHours=to!int(environment.get("NEKO_FILES_CORRECTION_HOURS","24"));
    enforce(fileSettings.correctionHours>=0 && fileSettings.correctionHours<=168,"invalid_setting_NEKO_FILES_CORRECTION_HOURS");
    fileSettings.allowUnscanned=environment.get("NEKO_FILES_ALLOW_UNSCANNED","0")=="1";
    fileSettings.retention=RetentionYears(cast(int)positive("NEKO_RETENTION_LETTER_YEARS",6,100),cast(int)positive("NEKO_RETENTION_VOUCHER_YEARS",8,100),cast(int)positive("NEKO_RETENTION_BOOKS_YEARS",10,100));
    FileService files;
    if(pg !is null) {
        MalwareScanner scanner;
        auto clamd=environment.get("NEKO_CLAMD","");
        if(clamd.length) { import std.string : lastIndexOf; auto i=clamd.lastIndexOf(':'); enforce(i>0,"invalid_clamd_address"); scanner=new ClamdScanner(clamd[0..i],to!ushort(clamd[i+1..$])); }
        files=new FileService(new PostgresFiles(pg),new FilesystemContent(environment.get("NEKO_FILES_ROOT","data/files")),scanner,new IdentityAuthorization(iam),moduleAccess,new UuidGenerator,new ArgonCredentials,fileSettings,(){import std.datetime : Clock;return Clock.currTime.toUnixTime();});
    }
    registerFiles(router,iam,audit,files);
    registerContributions(router, catalog, iam, audit, moduleAccess, customers, products);
    registerIAM(router, iam, audit);
    registerNotifications(router,iam,audit,notifications);
    registerPreferences(router,iam,audit,preferences);
    registerAudit(router, iam, audit);
    registerHttp(router, customers, registry, iam, audit, moduleAccess, events);
    router.get("/ready", (HTTPServerRequest req, HTTPServerResponse res) {
        securityHeaders(res);
        try {
            if(pg !is null) pg.query("SELECT 1");
            else identityStore.tenants();
        } catch(Exception) {
            res.statusCode=503;
            res.writeBody(`{"status":"unavailable"}`, "application/json");
            return;
        }
        res.writeBody(`{"status":"ready"}`, "application/json");
    });
    auto settings = new HTTPServerSettings;
    settings.bindAddresses = [environment.get("NEKO_BIND", "127.0.0.1")];
    settings.port = 8080;
    // Applies to all routes; JSON routes enforce their own smaller limit in requestJson.
    settings.maxRequestSize = fileSettings.maxBytes + (1UL << 20);
    listenHTTP(settings, router);
    // Opt-in until the target vibe.d and PostgreSQL runtime have been validated.
    Timer workerTimer;
    bool workerArmed;
    if(pg !is null && environment.get("NEKO_OUTBOX_WORKER","0")=="1") {
        workerDb=new Postgres(dsn,1);
        workerDb.checkSchema();
        auto workerBus=new EventBus;
        workerBus.subscribe("sales.delivery.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.receipt.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("inventory.warehouse.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("inventory.location.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("inventory.movement.posted.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.receipt.posted.v1",new InventoryReceiptConsumer(workerDb));
        workerBus.subscribe("sales.delivery.shipped.v1",new InventoryShipmentConsumer(workerDb));
        workerBus.subscribe("purchase.receipt.posted.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.receipt.cancelled.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.delivery.released.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.delivery.shipped.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.delivery.cancelled.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.order.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.order.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.order.released.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.order.cancelled.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.requisition.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.requisition.submitted.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.requisition.approved.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.requisition.rejected.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.requisition.cancelled.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.requisition.converted.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.rfq.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.supplierquote.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("purchase.supplierquote.awarded.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.quotation.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.quotation.released.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.quotation.rejected.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.quotation.converted.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.order.released.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("sales.order.cancelled.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("crm.customer.created.v1",new ReceiptHandler(workerDb));
        workerBus.subscribe("crm.customer.created.v1",new CustomerCreatedNotification(new PostgresNotifications(workerDb)));
        auto worker=new PostgresEvents(workerDb,workerBus);
        size_t cursor;
        workerTimer=setTimer(5.seconds, () {
            try {
                auto tenants=iam.tenants();
                // Bound work per tick and rotate the starting point for fairness.
                if(!tenants.length) return;
                size_t count=tenants.length<8?tenants.length:8;
                foreach(i;0..count){
                    auto t=tenants[(cursor+i)%tenants.length];
                    if(t.active) try { worker.dispatchOne(t.id); }
                    catch(Exception){stderr.writeln("outbox_dispatch_failed");}
                }
                cursor=(cursor+count)%tenants.length;
            } catch(Exception){stderr.writeln("outbox_tick_failed");}
        }, true);
        workerArmed=true;
    }
    scope(exit) if(workerArmed) workerTimer.stop();
    Timer fileTimer;
    if(files !is null) {
        size_t round;
        fileTimer=setTimer(1.hours, () {
            try {
                foreach(t;iam.tenants()) if(t.active) {
                    // One tenant's failure must not stop the others.
                    try { files.maintain(t.id); if(round%24==0) files.sweep(t.id); }
                    catch(Exception){stderr.writeln("file_maintenance_failed");}
                }
            } catch(Exception){stderr.writeln("file_maintenance_failed");}
            round++;
        }, true);
    }
    scope(exit) if(files !is null) fileTimer.stop();
    runApplication();
}
