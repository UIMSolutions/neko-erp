module neko.persistence.adapters.postgres;
import neko.persistence.application.ports;
import std.string : toStringz, fromStringz;
import std.exception : enforce;
import std.file : readText;
import std.conv : to;
import core.thread : Thread, Fiber;

extern(C) {
    struct PGconn; struct PGresult;
    PGconn* PQconnectdb(const char*);
    int PQstatus(const PGconn*);
    int PQtransactionStatus(const PGconn*);
    char* PQcmdStatus(PGresult*);
    void PQfinish(PGconn*);
    PGresult* PQexec(PGconn*, const char*);
    PGresult* PQexecParams(PGconn*, const char*, int, const(uint)*, const(char*)*, const(int)*, const(int)*, int);
    int PQresultStatus(const PGresult*);
    int PQntuples(const PGresult*);
    int PQnfields(const PGresult*);
    char* PQgetvalue(const PGresult*, int, int);
    int PQgetisnull(const PGresult*, int, int);
    void PQclear(PGresult*);
}

// Thread-affine bounded pool. Synchronous libpq; transaction callbacks must not yield.
final class Postgres : UnitOfWork {
    private string dsn;
    private Thread owner;
    private size_t capacity;
    private PGconn*[] idle;
    private PGconn*[Fiber] transactions;
    private size_t leased;
    private bool closed;
    this(string dsn, size_t capacity = 4) {
        enforce(capacity >= 1 && capacity <= 32, "invalid_pool_capacity");
        this.dsn = dsn; this.capacity = capacity; owner = Thread.getThis();
        auto connection = acquire();
        release(connection);
    }
    private void checkOwner() { enforce(Thread.getThis() is owner, "postgres_wrong_thread"); }
    private bool clean(PGconn* c) { return c !is null && PQstatus(c)==0 && PQtransactionStatus(c)==0; }
    private PGconn* acquire() {
        checkOwner(); enforce(!closed,"postgres_closed");
        while(idle.length) {
            auto c=idle[$-1]; idle.length=idle.length-1;
            if(clean(c)) { ++leased; return c; }
            PQfinish(c);
        }
        enforce(leased < capacity,"postgres_pool_exhausted");
        auto c=PQconnectdb(toStringz(dsn));
        if(!clean(c)) { if(c !is null) PQfinish(c); throw new Exception("postgres_connection_failed"); }
        ++leased; return c;
    }
    private void release(PGconn* c) {
        --leased;
        if(!closed && clean(c)) {
            // Remove session-local state before any other borrower can use this connection.
            auto r=PQexec(c,"DISCARD ALL");
            bool ok=r !is null && PQresultStatus(r)==1;
            if(r !is null) PQclear(r);
            if(ok && clean(c)) { idle~=c; return; }
        }
        PQfinish(c);
    }
    void close() {
        checkOwner(); closed=true;
        foreach(c;idle) PQfinish(c);
        idle.length=0;
        // Outstanding leases are closed when returned, never while in use.
    }
    bool hasTransaction() { return current() !is null; }
    private PGconn* current() {
        checkOwner();
        auto p=Fiber.getThis() in transactions;
        return p is null ? null : *p;
    }
    private string[][] rows(PGresult* r) {
        enforce(r !is null, "postgres_result_missing");
        scope(exit) PQclear(r);
        auto status = PQresultStatus(r);
        enforce(status == 1 || status == 2, "postgres_query_failed");
        string[][] result;
        foreach(i; 0 .. PQntuples(r)) {
            string[] row;
            foreach(j; 0 .. PQnfields(r)) {
                enforce(PQgetisnull(r,i,j)==0,"unexpected_null");
                row ~= fromStringz(PQgetvalue(r,i,j)).idup;
            }
            result ~= row;
        }
        return result;
    }
    private string[][] execute(PGconn* c, string sql, string[] args) {
        const(char*)[] values;
        foreach(a; args) { foreach(ch; a) enforce(ch != '\0',"invalid_sql_parameter"); values ~= toStringz(a); }
        return rows(PQexecParams(c,toStringz(sql),cast(int)values.length,null,values.ptr,null,null,0));
    }
    string[][] query(string sql, string[] args = []) {
        auto c=current();
        if(c !is null) return execute(c,sql,args);
        c=acquire(); scope(exit) release(c);
        return execute(c,sql,args);
    }
    // Context is transaction-local. Each repository query sets its own context.
    string[][] scopedQuery(string tenant, string sql, string[] args = []) {
        enforce(tenant.length != 0,"tenant_required");
        string[][] result;
        void run() {
            query("SELECT set_config('neko.tenant_id',$1,true)",[tenant]);
            result=query(sql,args);
        }
        if(current() !is null) run(); else transaction(&run);
        return result;
    }
    private void script(string sql) { auto c=current(); enforce(c !is null,"transaction_required"); rows(PQexec(c,toStringz(sql))); }
    void transaction(void delegate() work) {
        enforce(current() is null,"nested_transaction_not_supported");
        auto c=acquire(); scope(exit) release(c);
        auto fiber=Fiber.getThis();
        transactions[fiber]=c;
        scope(exit) transactions.remove(fiber);
        try {
            execute(c,"BEGIN",[]);
            work();
            // A swallowed SQL error must not be reported as a successful commit.
            enforce(PQtransactionStatus(c)==2,"postgres_transaction_not_committable");
            auto r=PQexec(c,"COMMIT");
            enforce(r !is null,"postgres_commit_outcome_unknown");
            scope(exit) PQclear(r);
            enforce(PQresultStatus(r)==1 && fromStringz(PQcmdStatus(r))=="COMMIT","postgres_commit_failed_or_unknown");
        } catch(Throwable e) {
            // Never replay a failed transaction; COMMIT outcome can be ambiguous.
            if(PQstatus(c)==0 && PQtransactionStatus(c)!=0) {
                auto r=PQexec(c,"ROLLBACK"); if(r !is null) PQclear(r);
            }
            throw e;
        }
    }
    void migrate() {
        transaction({
            query("SELECT pg_advisory_xact_lock(70408001)::text");
            query("CREATE TABLE IF NOT EXISTS neko_schema_migrations(version integer PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())");
            auto versions=query("SELECT version FROM neko_schema_migrations ORDER BY version");
            enforce(versions.length<=55,"unsupported_schema_version");
            foreach(i,row;versions) enforce(to!int(row[0])==i+1,"invalid_schema_history");
            if(versions.length<1) { script(readText("migrations/postgresql/001_initial.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(1)"); }
            if(versions.length<2) { script(readText("migrations/postgresql/002_outbox.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(2)"); }
            if(versions.length<3) { script(readText("migrations/postgresql/003_events.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(3)"); }
            if(versions.length<4) { script(readText("migrations/postgresql/004_rls.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(4)"); }
            if(versions.length<5) { script(readText("migrations/postgresql/005_notifications.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(5)"); }
            if(versions.length<6) { script(readText("migrations/postgresql/006_preferences.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(6)"); }
            if(versions.length<7) { script(readText("migrations/postgresql/007_partners.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(7)"); }
            if(versions.length<8) { script(readText("migrations/postgresql/008_partner_details.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(8)"); }
            if(versions.length<9) { script(readText("migrations/postgresql/009_partner_roles_links.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(9)"); }
            if(versions.length<10) { script(readText("migrations/postgresql/010_partner_finance.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(10)"); }
            if(versions.length<11) { script(readText("migrations/postgresql/011_number_ranges.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(11)"); }
            if(versions.length<12) { script(readText("migrations/postgresql/012_custom_fields.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(12)"); }
            if(versions.length<13) { script(readText("migrations/postgresql/013_partner_lifecycle.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(13)"); }
            if(versions.length<14) { script(readText("migrations/postgresql/014_products.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(14)"); }
            if(versions.length<15) { script(readText("migrations/postgresql/015_product_categories.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(15)"); }
            if(versions.length<16) { script(readText("migrations/postgresql/016_product_variants.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(16)"); }
            if(versions.length<17) { script(readText("migrations/postgresql/017_product_suppliers.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(17)"); }
            if(versions.length<18) { script(readText("migrations/postgresql/018_product_prices.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(18)"); }
            if(versions.length<19) { script(readText("migrations/postgresql/019_product_lifecycle.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(19)"); }
            if(versions.length<20) { script(readText("migrations/postgresql/020_sales_orders.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(20)"); }
            if(versions.length<21) { script(readText("migrations/postgresql/021_sales_lifecycle.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(21)"); }
            if(versions.length<22) { script(readText("migrations/postgresql/022_sales_quotations.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(22)"); }
            if(versions.length<23) { script(readText("migrations/postgresql/023_quotation_conversion.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(23)"); }
            if(versions.length<24) { script(readText("migrations/postgresql/024_tax_registry.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(24)"); }
            if(versions.length<25) { script(readText("migrations/postgresql/025_sales_calculation.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(25)"); }
            if(versions.length<26) { script(readText("migrations/postgresql/026_sales_addresses.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(26)"); }
            if(versions.length<27) { script(readText("migrations/postgresql/027_sales_deliveries.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(27)"); }
            if(versions.length<28) { script(readText("migrations/postgresql/028_delivery_lifecycle.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(28)"); }
            if(versions.length<29) { script(readText("migrations/postgresql/029_purchase_orders.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(29)"); }
            if(versions.length<30) { script(readText("migrations/postgresql/030_purchase_lifecycle.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(30)"); }
            if(versions.length<31) { script(readText("migrations/postgresql/031_purchase_requisitions.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(31)"); }
            if(versions.length<32) { script(readText("migrations/postgresql/032_requisition_conversion.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(32)"); }
            if(versions.length<33) { script(readText("migrations/postgresql/033_purchase_rfqs.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(33)"); }
            if(versions.length<34) { script(readText("migrations/postgresql/034_supplier_quotations.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(34)"); }
            if(versions.length<35) { script(readText("migrations/postgresql/035_supplier_award.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(35)"); }
            if(versions.length<36) { script(readText("migrations/postgresql/036_purchase_receipts.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(36)"); }
            if(versions.length<37) { script(readText("migrations/postgresql/037_inventory_master.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(37)"); }
            if(versions.length<38) { script(readText("migrations/postgresql/038_inventory_ledger.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(38)"); }
            if(versions.length<39) { script(readText("migrations/postgresql/039_inventory_hardening.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(39)"); }
            if(versions.length<40) { script(readText("migrations/postgresql/040_inventory_lock_permissions.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(40)"); }
            if(versions.length<41) { script(readText("migrations/postgresql/041_inventory_receipts.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(41)"); }
            if(versions.length<42) { script(readText("migrations/postgresql/042_inventory_reservations.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(42)"); }
            if(versions.length<43) { script(readText("migrations/postgresql/043_inventory_reservation_lifecycle.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(43)"); }
            if(versions.length<44) { script(readText("migrations/postgresql/044_inventory_shipments.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(44)"); }
            if(versions.length<45) { script(readText("migrations/postgresql/045_files.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(45)"); }
            if(versions.length<46) { script(readText("migrations/postgresql/046_marketing.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(46)"); }
            if(versions.length<47) { script(readText("migrations/postgresql/047_fleet.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(47)"); }
            if(versions.length<48) { script(readText("migrations/postgresql/048_qualifications.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(48)"); }
            if(versions.length<49) { script(readText("migrations/postgresql/049_consumption.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(49)"); }
            if(versions.length<50) { script(readText("migrations/postgresql/050_fleet_service.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(50)"); }
            if(versions.length<51) { script(readText("migrations/postgresql/051_fleet_meters.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(51)"); }
            if(versions.length<52) { script(readText("migrations/postgresql/052_fleet_recurrence.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(52)"); }
            if(versions.length<53) { script(readText("migrations/postgresql/053_dealer_plates.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(53)"); }
            if(versions.length<54) { script(readText("migrations/postgresql/054_test_drives.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(54)"); }
            if(versions.length<55) { script(readText("migrations/postgresql/055_plate_stock.sql")); query("INSERT INTO neko_schema_migrations(version) VALUES(55)"); }
        });
    }
    void checkSchema() {
        auto v=query("SELECT version FROM neko_schema_migrations ORDER BY version");
        enforce(v.length==55,"migration_required");
        foreach(i,row;v) enforce(to!int(row[0])==i+1,"invalid_schema_history");
    }
}
