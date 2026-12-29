// SPDX-License-Identifier: Apache-2.0
module neko.crm.marketing.http;

import neko.crm.marketing.service;
import neko.crm.application.service : CustomerForbidden, CustomerConflict;
import neko.audit.adapters.http : audited;
import neko.audit.application.service : AuditService;
import neko.iam.adapters.http : token, send;
import neko.iam.application.service : IdentityService;
import neko.platform.adapters.requestjson : requestJson;
import std.json : JSONValue, JSONException;
import vibe.vibe;

private JSONValue dto(MarketingEvent item) {
    return JSONValue(["id":item.id, "organization":item.organization, "title":item.title, "date":item.date]);
}

void registerMarketing(URLRouter router, IdentityService iam, AuditService audit, MarketingService service) {
    static foreach (method; ["GET","POST"]) {
        static foreach (path; ["marketing-events","marketing-registrations"]) {
            audited(router, iam, audit, method, "/api/v1/" ~ path, (HTTPServerRequest req, HTTPServerResponse res) {
                auto k = token(req);
                if (!iam.principal(k).length) return send(res, JSONValue(["error":"unauthorized"]), 401);
                if (service is null) return send(res, JSONValue(["error":"postgres_required"]), 409);
                try {
                    static if (method == "GET") {
                        static if (path == "marketing-events") {
                            JSONValue[] items;
                            foreach (item; service.list(k)) items ~= dto(item);
                            send(res, JSONValue(["items":JSONValue(items),
                                "organizations":JSONValue(service.writableOrganizations(k))]));
                        } else {
                            auto ids = service.participants(k, req.query.get("eventId", ""));
                            send(res, JSONValue(["customers":JSONValue(ids)]));
                        }
                    } else {
                        auto j = requestJson(req);
                        static if (path == "marketing-events") {
                            auto item = service.create(k, j["organization"].str, j["title"].str, j["date"].str);
                            send(res, dto(item), 201);
                        } else {
                            service.register(k, j["eventId"].str, j["customer"].str);
                            send(res, JSONValue(["status":"registered"]), 201);
                        }
                    }
                } catch (JSONException) { send(res, JSONValue(["error":"invalid_request"]), 400); }
                  catch (CustomerForbidden) { send(res, JSONValue(["error":"forbidden"]), 403); }
                  catch (InvalidEvent) { send(res, JSONValue(["error":"invalid_event"]), 422); }
                  catch (CustomerConflict) { send(res, JSONValue(["error":"registration_conflict"]), 409); }
            });
        }
    }
}
