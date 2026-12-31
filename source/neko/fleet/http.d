// SPDX-License-Identifier: Apache-2.0
module neko.fleet.http;

import neko.fleet.service;
import neko.audit.adapters.http : audited;
import neko.audit.application.service : AuditService;
import neko.iam.adapters.http : token, send;
import neko.iam.application.service : IdentityService;
import neko.platform.adapters.requestjson : requestJson;
import std.json : JSONValue, JSONException;
import vibe.vibe;
import std.datetime : Date, Clock, UTC;

private JSONValue dto(ServiceEntry e, Date today) {
    auto obj = JSONValue(["id":e.id,"kind":e.kind,"reference":e.reference,"starts":e.starts,"ends":e.ends,
        "outcome":e.outcome,"completed":e.completed,"status":serviceStatus(e,today),
        "unit":e.unit,"interval":e.interval,"limit":e.limit,
        "repeatDays":e.repeatDays,"previousId":e.previousId]);
    obj["checklist"] = JSONValue(e.checklist);
    obj["results"] = JSONValue(e.results);
    return obj;
}

private string[] labels(JSONValue j, string field) {
    string[] values;
    if (field in j) foreach (v; j[field].array) {
        if (values.length == 12) throw new InvalidFleet;
        values ~= v.str;
    }
    return values;
}

private JSONValue dto(Vehicle v) {
    return JSONValue(["id":v.id, "organization":v.organization, "number":v.number, "model":v.model, "plate":v.plate]);
}

private JSONValue dto(Assignment a) {
    auto obj = JSONValue(["id":a.id, "destination":a.destination, "starts":a.starts, "ends":a.ends]);
    if (a.reference.length) {
        obj["reference"] = a.reference;
        obj["begins"] = a.begins;
        obj["until"] = a.until;
        obj["loanState"] = a.loanState;
        obj["plate"] = a.plate;
        obj["canIssue"] = a.canIssue;
    }
    return obj;
}

void registerFleet(URLRouter router, IdentityService iam, AuditService audit, FleetService service) {
    static foreach (route; ["GET vehicles", "POST vehicles", "GET assignments", "POST assignments", "POST cancel", "GET service", "POST service", "POST finish", "POST meter", "POST plates", "POST plates/return", "POST drives", "POST drives/issue", "POST plates/stock"]) {{
        import std.string : split;
        enum parts = route.split(" ");
        audited(router, iam, audit, parts[0], "/api/v1/fleet/" ~ parts[1], (HTTPServerRequest req, HTTPServerResponse res) {
            auto k = token(req);
            if (!iam.principal(k).length) return send(res, JSONValue(["error":"unauthorized"]), 401);
            if (service is null) return send(res, JSONValue(["error":"postgres_required"]), 409);
            try {
                static if (route == "POST plates/stock") {
                    auto j = requestJson(req);
                    service.manageStock(k,j["vehicle"].str,j["plate"].str,j["action"].str);
                    send(res,JSONValue(["status":"updated"]));
                } else static if (route == "POST plates" || route == "POST plates/return") {
                    auto j = requestJson(req);
                    static if (route == "POST plates") {
                        auto id = service.issuePlate(k,j["vehicle"].str,j["plate"].str,
                            "trip" in j ? j["trip"].str : "");
                        send(res, JSONValue(["id":id]),201);
                    } else {
                        service.returnPlate(k,j["vehicle"].str,j["id"].str);
                        send(res, JSONValue(["status":"returned"]));
                    }
                } else static if (route == "GET service" || route == "POST service" || route == "POST finish" || route == "POST meter") {
                    auto today = cast(Date) Clock.currTime(UTC());
                    res.headers["Cache-Control"] = "no-store";
                    static if (route == "GET service") {
                        bool writable, plateManager;
                        JSONValue[] loans, inventory;
                        StockPlate[] stock;
                        foreach (loan; service.loans(k,req.query.get("vehicle",""),plateManager,stock))
                            loans ~= JSONValue(["id":loan.id,"plate":loan.plate,"trip":loan.trip,
                                "issued":loan.issued,"returned":loan.returned]);
                        foreach (item; stock)
                            inventory ~= JSONValue(["plate":item.plate,"status":item.status]);
                        JSONValue[] items, readings;
                        Meter[] meters;
                        foreach (entry; service.entries(k,req.query.get("vehicle",""),writable,meters))
                            items ~= dto(entry,today);
                        foreach (m; meters)
                            readings ~= JSONValue(["unit":m.unit,"value":m.value,"recorded":m.recorded]);
                        send(res, JSONValue(["items":JSONValue(items),"meters":JSONValue(readings),"writable":JSONValue(writable),
                            "stock":JSONValue(inventory),"plateManager":JSONValue(plateManager),"loans":JSONValue(loans),
                            "asOf":JSONValue(today.toISOExtString())]));
                    } else {
                        auto j = requestJson(req);
                        static if (route == "POST service") {
                            auto entry = ServiceEntry("",j["kind"].str,j["reference"].str,j["starts"].str,j["ends"].str);
                            entry.repeatDays = "repeatDays" in j ? j["repeatDays"].str : "";
                            entry.unit = "unit" in j ? j["unit"].str : "";
                            entry.interval = "interval" in j ? j["interval"].str : "";
                            entry.limit = "limit" in j ? j["limit"].str : "";
                            entry.checklist = labels(j,"checklist");
                            send(res, dto(service.plan(k,j["vehicle"].str,entry),today),201);
                        } else static if (route == "POST meter") {
                            service.record(k,j["vehicle"].str,Meter(j["unit"].str,j["value"].str));
                            send(res, JSONValue(["status":"recorded"]),201);
                        } else {
                            service.finish(k,j["vehicle"].str,j["id"].str,j["outcome"].str,today.toISOExtString(),
                                labels(j,"results"),"stopSeries" in j ? j["stopSeries"].boolean : false);
                            send(res, JSONValue(["status":"completed"]));
                        }
                    }
                } else static if (route == "GET vehicles") {
                    JSONValue[] items;
                    foreach (v; service.list(k)) items ~= dto(v);
                    send(res, JSONValue(["items":JSONValue(items),
                        "owners":JSONValue(service.organizations(k,false)),
                        "assignmentScopes":JSONValue(service.organizations(k,true))]));
                } else static if (route == "GET assignments") {
                    JSONValue[] rows;
                    foreach (a; service.schedule(k, req.query.get("vehicle",""), req.query.get("starts",""),
                            req.query.get("ends",""))) rows ~= dto(a);
                    send(res, JSONValue(["available":JSONValue(rows.length == 0), "items":JSONValue(rows)]));
                } else {
                    auto j = requestJson(req);
                    static if (route == "POST vehicles") {
                        auto v = Vehicle("", j["organization"].str, j["number"].str, j["model"].str,
                            "plate" in j ? j["plate"].str : "");
                        send(res, dto(service.create(k,v)), 201);
                    } else static if (route == "POST drives") {
                        auto a = Assignment("",j["destination"].str,j["date"].str,j["date"].str,
                            j["reference"].str,j["begins"].str,j["until"].str);
                        a.plate = "plate" in j ? j["plate"].str : "";
                        import std.datetime : TimeOfDay;
                        auto now = Clock.currTime(UTC());
                        send(res,dto(service.planDrive(k,j["vehicle"].str,a,cast(Date) now,
                            (cast(TimeOfDay) now).toISOExtString()[0..5])),201);
                    } else static if (route == "POST drives/issue") {
                        auto id = service.dispatch(k,j["vehicle"].str,j["destination"].str,j["id"].str,j["plate"].str);
                        send(res,JSONValue(["id":id]),201);
                    } else static if (route == "POST assignments") {
                        auto a = Assignment("", j["destination"].str, j["starts"].str, j["ends"].str);
                        send(res, dto(service.assign(k,j["vehicle"].str,a)), 201);
                    } else {
                        service.cancel(k,j["vehicle"].str,j["id"].str,j["destination"].str);
                        send(res, JSONValue(["status":"cancelled"]));
                    }
                }
            } catch (JSONException) { send(res, JSONValue(["error":"invalid_request"]), 400); }
              catch (FleetDenied) { send(res, JSONValue(["error":"forbidden"]), 403); }
              catch (InvalidFleet) { send(res, JSONValue(["error":"invalid_fleet_input"]), 422); }
              catch (FleetConflict e) { send(res, JSONValue(["error":e.msg]), 409); }
        });
    }}
}
