// SPDX-License-Identifier: Apache-2.0
module neko.fleet.service;

import neko.authorization.application.ports : AuthorizationPort;
import neko.authorization.domain.model : AccessFilter, Resource;
import neko.platform.moduleaccess : ModuleAccess;
import std.algorithm : canFind;
import std.datetime.date : Date;
import std.string : strip;
import std.conv : to;
import std.uuid : randomUUID;

class InvalidFleet : Exception { this() { super("invalid_fleet_input"); } }
class FleetDenied : Exception { this() { super("forbidden"); } }
class FleetConflict : Exception { this(string reason) { super(reason); } }

struct Vehicle {
    string id, organization, number, model, plate;
}
struct Assignment {
    string id, destination, starts, ends;
    string reference, begins, until, loanState, plate;
    bool canIssue;
}

private void checkDates(string starts, string ends) {
    if (starts > ends) throw new InvalidFleet;
    foreach (value; [starts, ends]) {
        if (value.length != 10) throw new InvalidFleet;
        Date day;
        try { day = Date.fromISOExtString(value); }
        catch (Exception) { throw new InvalidFleet; }
        if (day.year < 1 || day.toISOExtString() != value) throw new InvalidFleet;
    }
}

private void validate(ref Vehicle v) {
    import std.ascii : isAlphaNum, toUpper;
    auto number = v.number.strip.dup;
    foreach (ref char c; number) c = toUpper(c);
    v.number = number.idup;
    v.model = v.model.strip;
    v.plate = v.plate.strip;
    if (!v.number.length || v.number.length > 32 || !v.model.length || v.model.length > 120 ||
        v.plate.length > 32 || v.model.canFind('\0') || v.plate.canFind('\0')) throw new InvalidFleet;
    foreach (i, c; v.number)
        if (!isAlphaNum(c) && !(i && (c == '-' || c == '.'))) throw new InvalidFleet;
}

struct Meter {
    string unit, value, recorded;
}

private long number(string value) {
    if (!value.length || value.length > 9) throw new InvalidFleet;
    foreach (c; value) if (c < '0' || c > '9') throw new InvalidFleet;
    return value.to!long;
}

struct PlateLoan {
    string id, plate, trip, issued, returned;
}

private string plateKey(string input) {
    import std.uni : toUpper;
    if (input.length > 48) throw new InvalidFleet;
    string key;
    size_t count;
    foreach (dchar c; input) {
        if (c == ' ' || c == '-') continue;
        if (!(c >= 'A' && c <= 'Z') && !(c >= 'a' && c <= 'z') &&
            !(c >= '0' && c <= '9') && !"ÄÖÜäöü"d.canFind(c)) throw new InvalidFleet;
        key ~= c.toUpper;
        ++count;
    }
    if (count < 2 || count > 16) throw new InvalidFleet;
    return key;
}

struct StockPlate {
    string plate, status;
}

interface FleetStore {
    StockPlate[] stock(string tenant, string vehicle);
    bool manageStock(string tenant, string vehicle, string plate, string action);
    PlateLoan[] loans(string tenant, string vehicle);
    bool dispatch(string tenant, string vehicle, string destination, string drive, PlateLoan loan);
    bool issuePlate(string tenant, string vehicle, PlateLoan loan);
    bool returnPlate(string tenant, string vehicle, string id);
    Meter[] meters(string tenant, string vehicle);
    bool record(string tenant, string vehicle, Meter meter);
    ServiceEntry[] entries(string tenant, string vehicle);
    bool addEntry(string tenant, string vehicle, ServiceEntry entry);
    string finish(string tenant, string vehicle, string id, string outcome, string today, string[] results, bool stop, string nextId);
    Vehicle[] vehicles(string tenant, string id);
    bool create(string tenant, Vehicle v);
    Assignment[] overlaps(string tenant, string vehicle, string starts, string ends);
    bool reserve(string tenant, string vehicle, Assignment a);
    bool cancel(string tenant, string vehicle, string id, string destination);
}

final class FleetService {
    private string plateScope(string key, string vehicle, out bool allowed) {
        auto f = reader(key);
        auto resource = resolve(f,vehicle);
        allowed = access.filter(key,"fleet.plates.manage").allows(resource);
        return f.tenant;
    }

    void manageStock(string key, string vehicle, string plate, string action) {
        bool allowed;
        auto tenant = plateScope(key,vehicle,allowed);
        if (!allowed) throw new FleetDenied;
        if (!["register","disable","enable"].canFind(action)) throw new InvalidFleet;
        if (!store.manageStock(tenant,vehicle,plateKey(plate),action))
            throw new FleetConflict("stock_conflict");
    }

    PlateLoan[] loans(string key, string vehicle, out bool allowed, out StockPlate[] stock) {
        auto tenant = plateScope(key,vehicle,allowed);
        if (!allowed) return null;
        stock = store.stock(tenant,vehicle);
        return store.loans(tenant,vehicle);
    }

    string issuePlate(string key, string vehicle, string plate, string trip) {
        bool allowed;
        auto tenant = plateScope(key,vehicle,allowed);
        if (!allowed) throw new FleetDenied;
        trip = trip.strip;
        if (trip.length > 80) throw new InvalidFleet;
        foreach (c; trip) if (c < 32 || c == 127) throw new InvalidFleet;
        auto loan = PlateLoan(randomUUID().toString(),plateKey(plate),trip);
        if (!store.issuePlate(tenant,vehicle,loan)) throw new FleetConflict("plate_unavailable");
        return loan.id;
    }

    string dispatch(string key, string vehicle, string destination, string drive, string plate) {
        auto tenant = authorize(key,vehicle,destination);
        bool allowed;
        plateScope(key,vehicle,allowed);
        if (!allowed) throw new FleetDenied;
        if (!drive.length || drive.canFind('\0')) throw new InvalidFleet;
        auto loan = PlateLoan(randomUUID().toString(),plateKey(plate));
        if (!store.dispatch(tenant,vehicle,destination,drive,loan)) throw new FleetConflict("drive_unavailable");
        return loan.id;
    }

    void returnPlate(string key, string vehicle, string id) {
        bool allowed;
        auto tenant = plateScope(key,vehicle,allowed);
        if (!allowed) throw new FleetDenied;
        if (!id.length || id.canFind('\0')) throw new InvalidFleet;
        if (!store.returnPlate(tenant,vehicle,id)) throw new FleetConflict("loan_not_open");
    }

    private string serviceScope(string key, string vehicle, out bool writable) {
        auto f = reader(key);
        auto resource = resolve(f, vehicle);
        writable = access.filter(key, "fleet.service.manage").allows(resource);
        return f.tenant;
    }

    ServiceEntry[] entries(string key, string vehicle, out bool writable, out Meter[] meters) {
        auto tenant = serviceScope(key, vehicle, writable);
        auto rows = store.entries(tenant,vehicle);
        meters = store.meters(tenant,vehicle);
        foreach (ref row; rows) row.attach(meters);
        return rows;
    }

    void record(string key, string vehicle, Meter meter) {
        bool writable;
        auto tenant = serviceScope(key, vehicle, writable);
        if (!writable) throw new FleetDenied;
        if (!["km","h"].canFind(meter.unit)) throw new InvalidFleet;
        number(meter.value);
        if (!store.record(tenant,vehicle,meter)) throw new FleetConflict("meter_not_increasing");
    }

    ServiceEntry plan(string key, string vehicle, ServiceEntry entry) {
        bool writable;
        auto tenant = serviceScope(key, vehicle, writable);
        if (!writable) throw new FleetDenied;
        if (!["inspection","maintenance","warranty"].canFind(entry.kind)) throw new InvalidFleet;
        entry.reference = entry.reference.strip;
        if (!entry.reference.length || entry.reference.length > 120) throw new InvalidFleet;
        foreach (c; entry.reference) if (c < 32 || c == 127) throw new InvalidFleet;
        checkDates(entry.starts,entry.ends);
        if (entry.kind != "warranty" && entry.starts != entry.ends) throw new InvalidFleet;
        if (entry.checklist.length > 12 || (entry.checklist.length && entry.kind != "inspection"))
            throw new InvalidFleet;
        foreach (i, ref label; entry.checklist) {
            label = label.strip;
            if (!label.length || label.length > 80 || entry.checklist[0..i].canFind(label))
                throw new InvalidFleet;
            foreach (c; label) if (c < 32 || c == 127) throw new InvalidFleet;
        }
        if (entry.unit.length) {
            if (!["km","h"].canFind(entry.unit) || entry.kind == "inspection") throw new InvalidFleet;
            entry.attach(store.meters(tenant,vehicle));
            if (entry.kind == "maintenance") {
                if (entry.limit.length || !number(entry.interval)) throw new InvalidFleet;
                if (!entry.current.length) throw new FleetConflict("meter_required");
                auto target = number(entry.current) + number(entry.interval);
                if (target > 999999999) throw new InvalidFleet;
                entry.limit = target.to!string;
            } else if (entry.interval.length || !number(entry.limit)) throw new InvalidFleet;
        } else if (entry.interval.length || entry.limit.length) throw new InvalidFleet;
        if (entry.repeatDays.length) {
            auto period = number(entry.repeatDays);
            if (entry.kind != "maintenance" || period < 1 || period > 3650) throw new InvalidFleet;
            entry.repeatDays = period.to!string;
        }
        entry.id = randomUUID().toString();
        if (!store.addEntry(tenant,vehicle,entry)) throw new FleetConflict("duplicate_entry");
        return entry;
    }

    void finish(string key, string vehicle, string id, string outcome, string today, string[] results, bool stop) {
        bool writable;
        auto tenant = serviceScope(key, vehicle, writable);
        if (!writable) throw new FleetDenied;
        if (!id.length || id.canFind('\0') || !["passed","failed","done"].canFind(outcome))
            throw new InvalidFleet;
        if (results.length > 12) throw new InvalidFleet;
        foreach (result; results) if (result != "passed" && result != "failed") throw new InvalidFleet;
        if (results.length && outcome != (results.canFind("failed") ? "failed" : "passed"))
            throw new InvalidFleet;
        auto conflict = store.finish(tenant, vehicle, id, outcome, today, results, stop, randomUUID().toString());
        if (conflict.length) throw new FleetConflict(conflict);
    }

    private FleetStore store;
    private AuthorizationPort access;
    private ModuleAccess modules;

    this(FleetStore store, AuthorizationPort access, ModuleAccess modules) {
        this.store = store;
        this.access = access;
        this.modules = modules;
    }

    private AccessFilter reader(string token) {
        auto f = access.filter(token, "fleet.vehicles.read");
        if (!f.granted || !f.tenant.length || !modules.enabled(f.tenant, "fleet")) throw new FleetDenied;
        return f;
    }

    string[] organizations(string token, bool booking) {
        auto f = reader(token);
        auto write = access.filter(token, booking ? "fleet.assignments.manage" : "fleet.vehicles.manage");
        string[] result;
        foreach (org; f.organizations) {
            auto r = Resource(f.tenant, org);
            if (f.allows(r) && write.allows(r)) result ~= org;
        }
        return result;
    }

    Vehicle[] list(string token) {
        auto f = reader(token);
        Vehicle[] result;
        foreach (v; store.vehicles(f.tenant, ""))
            if (f.allows(Resource(f.tenant, v.organization))) result ~= v;
        return result;
    }

    Vehicle create(string token, Vehicle v) {
        auto f = reader(token);
        auto r = Resource(f.tenant, v.organization);
        if (!f.allows(r) || !access.filter(token, "fleet.vehicles.manage").allows(r)) throw new FleetDenied;
        validate(v);
        v.id = randomUUID().toString();
        if (!store.create(f.tenant, v)) throw new FleetConflict("duplicate_fleet_number");
        return v;
    }

    private Resource resolve(AccessFilter f, string vehicle) {
        if (!vehicle.length || vehicle.canFind('\0')) throw new InvalidFleet;
        foreach (v; store.vehicles(f.tenant, vehicle)) {
            auto r = Resource(f.tenant, v.organization, v.id);
            if (v.id == vehicle && f.allows(r)) return r;
        }
        throw new FleetDenied;
    }

    Assignment[] schedule(string token, string vehicle, string starts, string ends) {
        auto f = reader(token);
        auto r = resolve(f, vehicle);
        checkDates(starts, ends);
        auto result = store.overlaps(f.tenant, r.id, starts, ends);
        auto manage = access.filter(token,"fleet.assignments.manage");
        auto plates = access.filter(token,"fleet.plates.manage");
        foreach (ref a; result) {
            auto target = Resource(f.tenant, a.destination);
            if (!f.allows(target) || (a.reference.length && (!manage.allows(r) || !manage.allows(target)))) {
                // A hidden destination still blocks the vehicle.
                a = Assignment("","",a.starts,a.ends);
            } else if (a.reference.length) {
                if (!plates.allows(r)) a.plate = "";
                else a.canIssue = !a.loanState.length;
            }
        }
        return result;
    }

    private string authorize(string token, string vehicle, string destination) {
        auto f = reader(token);
        auto owner = resolve(f, vehicle);
        auto target = Resource(f.tenant, destination);
        auto write = access.filter(token, "fleet.assignments.manage");
        if (!destination.length || !f.allows(target) || !write.allows(owner) || !write.allows(target))
            throw new FleetDenied;
        return f.tenant;
    }

    Assignment planDrive(string token, string vehicle, Assignment a, Date today, string now) {
        a.reference = a.reference.strip;
        if (!a.reference.length || a.reference.length > 80 || a.starts != a.ends ||
            a.starts < today.toISOExtString() || (a.starts == today.toISOExtString() && a.until <= now) ||
            a.begins >= a.until) throw new InvalidFleet;
        foreach (c; a.reference) if (c < 32 || c == 127) throw new InvalidFleet;
        foreach (t; [a.begins,a.until]) {
            if (t.length != 5 || t[2] != ':' || t[3] > '5' || t > "24:00") throw new InvalidFleet;
            foreach (i,c; t) if (i != 2 && (c < '0' || c > '9')) throw new InvalidFleet;
        }
        return assign(token,vehicle,a);
    }

    Assignment assign(string token, string vehicle, Assignment a) {
        auto tenant = authorize(token, vehicle, a.destination);
        checkDates(a.starts, a.ends);
        if (a.plate.length) {
            bool allowed;
            plateScope(token,vehicle,allowed);
            if (!allowed) throw new FleetDenied;
            a.plate = plateKey(a.plate);
        }
        a.id = randomUUID().toString();
        if (!store.reserve(tenant, vehicle, a))
            throw new FleetConflict(a.plate.length ? "reservation_conflict" : "vehicle_unavailable");
        return a;
    }

    void cancel(string token, string vehicle, string id, string destination) {
        auto tenant = authorize(token, vehicle, destination);
        if (!id.length || id.canFind('\0')) throw new InvalidFleet;
        if (!store.cancel(tenant, vehicle, id, destination)) throw new FleetConflict("assignment_not_active");
    }
}

unittest {
    import std.exception : assertThrown;
    checkDates("2028-02-29", "2028-02-29");
    assertThrown!InvalidFleet(checkDates("2027-02-29", "2027-03-01"));
    assertThrown!InvalidFleet(checkDates("2028-03-01", "2028-02-29"));
    auto v = Vehicle("", "", " ab-123 ", " Van ", "");
    validate(v);
    assert(v.number == "AB-123" && v.model == "Van");
    v.number = "-1";
    assertThrown!InvalidFleet(validate(v));
}

struct ServiceEntry {
    string id, kind, reference, starts, ends, outcome, completed;
    string unit, interval, limit, current;
    string[] checklist, results;
    string repeatDays, previousId;

    void attach(Meter[] meters) {
        foreach (m; meters) if (m.unit == unit) current = m.value;
    }
}

string serviceStatus(ServiceEntry entry, Date today) {
    import std.datetime : days;
    if (entry.outcome.length) return entry.outcome;
    auto end = Date.fromISOExtString(entry.ends);
    bool reached = entry.current.length && number(entry.current) >= number(entry.limit);
    if (entry.kind == "warranty") {
        if (today < Date.fromISOExtString(entry.starts)) return "future";
        if (today > end || reached) return "expired";
        if (entry.unit.length && !entry.current.length) return "unknown";
        return end <= today + 30.days ? "expiring" : "active";
    }
    if (today > end || (reached && number(entry.current) > number(entry.limit))) return "overdue";
    if (reached) return "due";
    if (today == end) return "due";
    return end <= today + 30.days ? "soon" : "planned";
}

unittest {
    auto entry = ServiceEntry("", "warranty", "W", "2028-01-01", "2028-02-29");
    assert(serviceStatus(entry,Date(2027,12,31)) == "future");
    assert(serviceStatus(entry,Date(2028,1,29)) == "active");
    assert(serviceStatus(entry,Date(2028,1,30)) == "expiring");
    assert(serviceStatus(entry,Date(2028,2,29)) == "expiring");
    assert(serviceStatus(entry,Date(2028,3,1)) == "expired");
    entry.kind = "inspection";
    assert(serviceStatus(entry,Date(2028,2,29)) == "due");
    assert(serviceStatus(entry,Date(2028,3,1)) == "overdue");
    entry.outcome = "failed";
    assert(serviceStatus(entry,Date(2028,3,1)) == "failed");
}
