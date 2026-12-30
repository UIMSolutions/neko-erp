// SPDX-License-Identifier: Apache-2.0
module neko.education.http;

import neko.education.service;
import neko.audit.adapters.http : audited;
import neko.audit.application.service : AuditService;
import neko.iam.adapters.http : token, send;
import neko.iam.application.service : IdentityService;
import neko.platform.adapters.requestjson : requestJson;
import std.json : JSONValue, JSONException;
import vibe.vibe;
import std.datetime : Date;

private JSONValue dto(Record r, Date today) {
    return JSONValue(["organization":r.organization,"person":r.person,"qualification":r.qualification,
        "certificate":r.certificate,"starts":r.starts,"ends":r.ends,"status":status(r,today)]);
}

void registerEducation(URLRouter router, IdentityService iam, AuditService audit, EducationService service) {
    static foreach (method; ["GET","POST"]) {
        audited(router, iam, audit, method, "/api/v1/education/records", (HTTPServerRequest req, HTTPServerResponse res) {
            auto k = token(req);
            if (!iam.principal(k).length) return send(res, JSONValue(["error":"unauthorized"]), 401);
            if (service is null) return send(res, JSONValue(["error":"postgres_required"]), 409);
            auto today = todayUTC();
            res.headers["Cache-Control"] = "no-store";
            try {
                static if (method == "GET") {
                    string[] writable;
                    JSONValue[] items;
                    foreach (r; service.list(k,writable)) items ~= dto(r,today);
                    send(res, JSONValue(["items":JSONValue(items),"organizations":JSONValue(writable),
                        "asOf":JSONValue(today.toISOExtString())]));
                } else {
                    auto j = requestJson(req);
                    auto r = Record(j["organization"].str,j["person"].str,j["qualification"].str,
                        j["certificate"].str,j["starts"].str,j["ends"].str);
                    send(res, dto(service.create(k,r),today), 201);
                }
            } catch (JSONException) { send(res, JSONValue(["error":"invalid_request"]), 400); }
              catch (AccessDenied) { send(res, JSONValue(["error":"forbidden"]), 403); }
              catch (InvalidRecord) { send(res, JSONValue(["error":"invalid_record"]), 422); }
              catch (DuplicateRecord) { send(res, JSONValue(["error":"duplicate_certificate"]), 409); }
        });
    }
}
