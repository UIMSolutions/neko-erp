// SPDX-License-Identifier: Apache-2.0
module neko.sustainability.service;

import neko.authorization.application.ports : AuthorizationPort;
import neko.authorization.domain.model : AccessFilter, Resource;
import neko.platform.moduleaccess : ModuleAccess;
import std.datetime : Date;
import std.string : strip;

class InvalidRecord : Exception { this() { super("invalid_record"); } }
class AccessDenied : Exception { this() { super("forbidden"); } }
class DuplicateRecord : Exception { this() { super("duplicate_consumption"); } }

struct Record {
    string organization, period, metric, meter, amount, monthlyTotal;
}

interface ConsumptionStore {
    Record[] list(string tenant);
    bool insert(string tenant, Record record);
}

string unitFor(string metric) {
    switch (metric) {
        case "energy": return "kWh";
        case "water": return "m³";
        case "fuel": return "L";
        default: throw new InvalidRecord;
    }
}

private void validate(ref Record r) {
    unitFor(r.metric);
    if (r.period.length != 7) throw new InvalidRecord;
    auto first = r.period ~ "-01";
    Date d;
    try { d = Date.fromISOExtString(first); }
    catch (Exception) { throw new InvalidRecord; }
    if (d.year < 1 || d.toISOExtString() != first) throw new InvalidRecord;
    r.meter = r.meter.strip;
    if (!r.meter.length || r.meter.length > 80) throw new InvalidRecord;
    foreach (c; r.meter) if (c < 32 || c == 127) throw new InvalidRecord;
    // Reject excess precision before PostgreSQL can round it.
    import std.string : split;
    if (r.amount.length > 16) throw new InvalidRecord;
    auto parts = r.amount.split(".");
    if (parts.length < 1 || parts.length > 2 || parts[0].length > 12 ||
        (parts.length == 2 && parts[1].length > 3)) throw new InvalidRecord;
    foreach (part; parts) {
        if (!part.length) throw new InvalidRecord;
        foreach (c; part) if (c < '0' || c > '9') throw new InvalidRecord;
    }
}

final class ConsumptionService {
    private ConsumptionStore store;
    private AuthorizationPort access;
    private ModuleAccess modules;
    this(ConsumptionStore store, AuthorizationPort access, ModuleAccess modules) {
        this.store = store;
        this.access = access;
        this.modules = modules;
    }

    private AccessFilter reader(string key) {
        auto f = access.filter(key, "sustainability.records.read");
        if (!f.granted || !f.tenant.length || !modules.enabled(f.tenant, "sustainability"))
            throw new AccessDenied;
        return f;
    }

    Record[] list(string key, out string[] writable) {
        auto f = reader(key);
        auto write = access.filter(key, "sustainability.records.create");
        foreach (org; f.organizations) {
            auto resource = Resource(f.tenant, org);
            if (org.length && f.allows(resource) && write.allows(resource)) writable ~= org;
        }
        Record[] rows;
        foreach (r; store.list(f.tenant))
            if (f.allows(Resource(f.tenant, r.organization))) rows ~= r;
        return rows;
    }

    Record create(string key, Record r) {
        auto f = reader(key);
        auto resource = Resource(f.tenant, r.organization);
        if (!r.organization.length || !f.allows(resource) ||
            !access.filter(key, "sustainability.records.create").allows(resource)) throw new AccessDenied;
        validate(r);
        if (!store.insert(f.tenant,r)) throw new DuplicateRecord;
        return r;
    }
}

unittest {
    import std.exception : assertThrown;
    auto r = Record("a","2028-02","water"," M1 ","0.001");
    validate(r);
    assert(r.meter == "M1" && unitFor(r.metric) == "m³");
    foreach (invalid; ["", "-1", "1e2", "1.", ".2", "1.0001", "1234567890123", "NaN", "1,2"]) {
        r.amount = invalid;
        assertThrown!InvalidRecord(validate(r));
    }
    r.amount = "0";
    validate(r);
    r.period = "2028-13";
    assertThrown!InvalidRecord(validate(r));
}
