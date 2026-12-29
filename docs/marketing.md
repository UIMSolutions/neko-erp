# CRM events

Open `/apps/marketing` or select **Events** in Sales. Select an existing event or
enter a title (up to 160 UTF-8 bytes), a calendar date and an organization.
Register an active customer of that organization once. The empty organization
requires its own explicit access scope. Start with **Business partners** if no
eligible customer exists. Existing registrations remain visible after deactivation
where the viewer can still read the customer.

## Deployment and permissions

Migrate PostgreSQL to 046 with the schema owner and reapply
`scripts/postgres-runtime-grants.sql` before starting a restricted runtime.
Both new tables use tenant policies. Their foreign keys include the tenant.
The registration key makes concurrent duplicate submissions conflict.
SQLite installations return HTTP 409 with `postgres_required`.

The CRM module must be enabled. Grant `crm.marketing.read` for event visibility
and additionally `crm.marketing.manage` to create events or registrations.
Participants also require `crm.customers.read` for the specific business partner.
The API uses the authenticated tenant and applies organization scopes on every
request. The page shows only visible registrations and does not expose a total
for hidden customers.

| Method and path under `/api/v1` | Input or result |
| --- | --- |
| GET `marketing-events` | Visible events and writable organization IDs |
| POST `marketing-events` | `{"organization":"sales","title":"Workshop","date":"2028-02-29"}` |
| GET `marketing-registrations?eventId=…` | Visible customer IDs |
| POST `marketing-registrations` | `{"eventId":"…","customer":"…"}` |

Creation returns 201. Duplicate registration returns 409. Invalid dates and
ineligible customers return 422. Missing access returns 403. The feature does
not send invitations, grant contact consent, or import archived records.
Editing, cancellation and capacity limits are outside this first version.

The disposable integration suite runs `tests/marketing_http.py`. With the same
fresh PostgreSQL environment and loopback endpoint, run
`python3 -B tests/marketing_browser.py` using Python Playwright and Chromium.
