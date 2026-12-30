// SPDX-License-Identifier: Apache-2.0
module neko.sustainability.http;

import neko.sustainability.service;
import neko.audit.adapters.http : audited;
import neko.audit.application.service : AuditService;
import neko.iam.adapters.http : token, send;
import neko.iam.application.service : IdentityService;
import neko.platform.adapters.requestjson : requestJson;
import std.json : JSONValue, JSONException;
import vibe.vibe;

private JSONValue dto(Record r) {
    auto result = JSONValue(["organization":r.organization,"period":r.period,"metric":r.metric,
        "unit":unitFor(r.metric),"meter":r.meter,"amount":r.amount]);
    if (r.monthlyTotal.length) result["monthlyTotal"] = r.monthlyTotal;
    return result;
}

void registerConsumption(URLRouter router, IdentityService iam, AuditService audit, ConsumptionService service) {
    static foreach (method; ["GET","POST"]) {
        audited(router, iam, audit, method, "/api/v1/sustainability/records", (HTTPServerRequest req, HTTPServerResponse res) {
            auto k = token(req);
            if (!iam.principal(k).length) return send(res, JSONValue(["error":"unauthorized"]), 401);
            if (service is null) return send(res, JSONValue(["error":"postgres_required"]), 409);
            res.headers["Cache-Control"] = "no-store";
            try {
                static if (method == "GET") {
                    string[] writable;
                    JSONValue[] items;
                    foreach (r; service.list(k,writable)) items ~= dto(r);
                    send(res, JSONValue(["items":JSONValue(items),"organizations":JSONValue(writable)]));
                } else {
                    auto j = requestJson(req);
                    if ("unit" in j && j["unit"].str != unitFor(j["metric"].str)) throw new InvalidRecord;
                    auto r = Record(j["organization"].str,j["period"].str,j["metric"].str,
                        j["meter"].str,j["amount"].str);
                    send(res, dto(service.create(k,r)), 201);
                }
            } catch (JSONException) { send(res, JSONValue(["error":"invalid_request"]), 400); }
              catch (AccessDenied) { send(res, JSONValue(["error":"forbidden"]), 403); }
              catch (InvalidRecord) { send(res, JSONValue(["error":"invalid_record"]), 422); }
              catch (DuplicateRecord) { send(res, JSONValue(["error":"duplicate_consumption"]), 409); }
        });
    }
}
