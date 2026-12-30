// SPDX-License-Identifier: Apache-2.0
module neko.education.service;

import neko.authorization.application.ports : AuthorizationPort;
import neko.authorization.domain.model : AccessFilter, Resource;
import neko.platform.moduleaccess : ModuleAccess;
import std.datetime : Date, Clock, UTC, days;
import std.string : strip;

class InvalidRecord : Exception { this() { super("invalid_record"); } }
class AccessDenied : Exception { this() { super("forbidden"); } }
class DuplicateRecord : Exception { this() { super("duplicate_certificate"); } }

struct Record {
    string organization, person, qualification, certificate, starts, ends;
}

interface EducationStore {
    Record[] list(string tenant);
    bool insert(string tenant, Record record);
}

private Date day(string value) {
    if (value.length != 10) throw new InvalidRecord;
    Date d;
    try { d = Date.fromISOExtString(value); }
    catch (Exception) { throw new InvalidRecord; }
    if (d.year < 1 || d.toISOExtString() != value) throw new InvalidRecord;
    return d;
}

Date todayUTC() { return cast(Date) Clock.currTime(UTC()); }

string status(Record r, Date today) {
    auto from = day(r.starts), until = day(r.ends);
    if (until < from) throw new InvalidRecord;
    if (today < from) return "future";
    if (today > until) return "expired";
    return until <= today + 30.days ? "expiring" : "valid";
}

private string clean(string s, size_t limit) {
    s = s.strip;
    if (!s.length || s.length > limit) throw new InvalidRecord;
    foreach (c; s) if (c < 32 || c == 127) throw new InvalidRecord;
    return s;
}

final class EducationService {
    private EducationStore store;
    private AuthorizationPort access;
    private ModuleAccess modules;
    this(EducationStore store, AuthorizationPort access, ModuleAccess modules) {
        this.store = store;
        this.access = access;
        this.modules = modules;
    }

    private AccessFilter reader(string key) {
        auto f = access.filter(key, "education.records.read");
        if (!f.granted || !f.tenant.length || !modules.enabled(f.tenant, "education"))
            throw new AccessDenied;
        return f;
    }

    Record[] list(string key, out string[] writable) {
        auto f = reader(key);
        auto write = access.filter(key, "education.records.create");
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
            !access.filter(key, "education.records.create").allows(resource)) throw new AccessDenied;
        r.person = clean(r.person,64);
        r.certificate = clean(r.certificate,80);
        r.qualification = clean(r.qualification,160);
        status(r, todayUTC());
        if (!store.insert(f.tenant,r)) throw new DuplicateRecord;
        return r;
    }
}

unittest {
    import std.exception : assertThrown;
    auto r = Record("a","12","First aid","C1","2028-01-01","2028-02-29");
    assert(status(r,Date(2027,12,31)) == "future");
    assert(status(r,Date(2028,1,29)) == "valid");
    assert(status(r,Date(2028,1,30)) == "expiring");
    assert(status(r,Date(2028,2,29)) == "expiring");
    assert(status(r,Date(2028,3,1)) == "expired");
    r.starts = "2028-03-01";
    assertThrown!InvalidRecord(status(r,Date(2028,2,1)));
    assertThrown!InvalidRecord(day("2027-02-29"));
}
