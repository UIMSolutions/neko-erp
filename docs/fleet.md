# Fleet management

Open `/apps/automotive` or select **Fuhrpark** under **Lager & Logistik**.
Register a vehicle with its owning organization, fleet number, model and
optional license plate. Numbers are unique per tenant and normalized to
uppercase. Use up to 32 ASCII letters, digits, dots or hyphens, beginning
with a letter or digit. The model and plate limits are 120 and 32 UTF-8 bytes.

Choose a vehicle and enter two calendar dates in YYYY-MM-DD format.
Both days count. A vehicle booked through Friday is available again on
Saturday unless another assignment starts then. Check availability and
select an active destination organization to reserve the vehicle.
Cancellation releases the entire period and retains the record.

Dealer plate loans are independent of permanent vehicle plates and
organization bookings. Use the test drive booking below to link a loan to a reservation.

## Deployment and permissions

Migrate PostgreSQL to 055 with the schema owner and reapply
`scripts/postgres-runtime-grants.sql` before using a restricted runtime.
The fleet module requires PostgreSQL. SQLite returns HTTP 409 with
`postgres_required`. The exclusion constraint uses built-in range types
and requires no additional PostgreSQL extension.

Grant `fleet.vehicles.read` for viewing, `fleet.vehicles.manage` for
registration and `fleet.assignments.manage` for reservation and cancellation.
Scope access to the relevant organizations. A reader who can see the vehicle
but lacks access to a destination sees the occupied period without the
destination details.

## API

All paths below are relative to `/api/v1/fleet`.

| Method and path | Parameters | Result |
| --- | --- | --- |
| GET /vehicles | — | Accessible vehicles and scopes |
| POST /vehicles | organization, number, model, optional plate | Register vehicle |
| GET /assignments | vehicle, starts, ends in query | Availability and overlapping active assignments |
| POST /assignments | vehicle, starts, ends, destination | Reserve vehicle |
| POST /cancel | vehicle, id, destination | Cancel assignment |

An availability response does not hold a reservation. PostgreSQL rejects
overlapping active bookings even for concurrent requests. On HTTP 409,
refresh the period before selecting another date.

Run `tests/fleet_http.py` against a disposable test instance for isolation,
permissions and concurrent booking checks. For an end-to-end UI test use
`tests/fleet_browser.py` with Playwright and Chromium on PostgreSQL.

## Inspections, maintenance and warranties

Open Fleet, choose a vehicle in the availability panel and review the service
list below it. The list shows the evaluation date in UTC. Reload to refresh.
The owning organization's `fleet.vehicles.read` permission controls visibility.
Grant `fleet.service.manage` in the same scope to create and finish entries.
The module must be enabled. Schema 055 and updated runtime grants are required.

- Give an inspection a reference and due date. Record a pass or failure once.
  A failed inspection remains visible. Plan a separate follow-up when needed.
- Schedule maintenance for one date and mark it done once. Both types show
  planned, due within 30 days, due today or overdue until completed.
- Enter a warranty reference, start date and inclusive end date. Status is
  future, active, expiring within 30 days (including today) or expired.

Completion uses the UTC date of submission and may precede the due date.
Entries cannot be edited or deleted via this API. These records support
planning only. They neither reserve the vehicle nor determine roadworthiness
or prevent bookings after a failed inspection. No notifications are sent.

### Service API

Use the existing `/api/v1/fleet` base. GET `/service?vehicle=<id>` returns
`items`, `meters`, `asOf` and `writable`. POST `/service` creates an entry.

```json
{"vehicle":"<id>","kind":"inspection","reference":"Annual check","starts":"2027-03-10","ends":"2027-03-10"}
```

Use the same date for both fields for inspection and maintenance. For
warranty, supply the covered interval. The trimmed reference is required
and limited to 120 UTF-8 bytes. The vehicle, kind, reference and start
date must be unique within the tenant.

POST `/finish` with `vehicle`, entry `id` and `outcome`. Inspections accept
`passed` or `failed`. Maintenance accepts `done`. The update is conditional
on an open matching entry. A conflicting submission returns HTTP 409.
Warranties expire by date or reading and cannot be completed manually.

### Meter readings and inspection lists

POST `/meter` with `{"vehicle":"<id>","unit":"km","value":"32000"}`.
Use whole kilometres (`km`) or operating hours (`h`) as decimal strings of
one to nine digits. Check the value before submission. Each vehicle has
two independent counters. A new reading must exceed the previous one
(409 on conflict). PostgreSQL records each accepted reading in the log
and returns the latest value and UTC timestamp per counter via GET
`/service`. There is no reset or correction endpoint. The same service
permissions apply to readings and checklists.

Optional fields for POST `/service` are as follows.

- For maintenance, add `"unit":"km","interval":"5000"`. A current reading
  is required. At 32000 km this fixes the target at 37000 km. Reaching it
  makes the task due and passing it makes it overdue. The earlier of the
  date and meter deadlines governs.
- For warranty, add `"unit":"h","limit":"1500"`. Coverage expires at
  1500 hours or after the inclusive end date. Within the calendar period,
  a missing reading yields `unknown`. Limits and intervals are positive
  and the resulting target cannot exceed 999999999.
- For inspection, add `"checklist":["Lights","Brakes"]`. Supply up to
  12 distinct trimmed labels of 1–80 UTF-8 bytes each. Submit the same
  number of ordered results in POST `/finish`, for example
  `"results":["passed","failed"],"outcome":"failed"`. Any failure
  requires a failed overall result. Without a list the original single
  outcome remains sufficient.

### Recurring maintenance

Enter a day interval when planning maintenance or send `"repeatDays":"30"`
in POST `/service`. Use a decimal string from 1 to 3650. An empty or omitted
interval keeps a one-time appointment, including all pre-052 entries.

On completion, the next due date is the UTC completion date plus that
interval, even for early or late service. If a meter interval is present,
record the latest reading **before** completing the work. For example,
completion at 32400 km with a 5000 km interval sets the next limit to
37400 km. The earlier deadline still applies. No background job is required.

POST `/finish` creates the next open entry and closes the previous one
in one transaction. Each successor exposes its predecessor as `previousId`.
A conflicting appointment or an out-of-range meter target returns HTTP 409
(`follow_up_conflict`) and leaves the original open. A repeated completion
returns HTTP 409 (`entry_not_open`). To finish without scheduling another
appointment, select the end-series checkbox or send `"stopSeries":true`
when completing a recurring entry.

## Dealer plates

Select a vehicle, choose an available dealer plate and optionally add a trip reference.
Confirm issue and record the return when the plate comes back. Issue and
return use the server clock in UTC. A loan stays open until explicitly
returned. The reference does not create a test drive or reservation.

Grant both `fleet.vehicles.read` and `fleet.plates.manage` in the vehicle's
organization. Service management alone grants no plate access. Check
existing roles after migration and assign the new permission as needed.

Schema 055 requires registration before issue, including for API clients.
Migration imports distinct dealer plates from loan history, keeping all
loans intact. The organization of the vehicle with the open loan takes
priority, otherwise the most recent issue determines ownership. Review
these assignments before rollout. Permanent vehicle plates are excluded.

- POST `/plates/stock` with `{"vehicle":"<id>","plate":"B-06 123","action":"register"}`.
  The selected vehicle determines the owning organization. All its
  vehicles share the same inventory. Normalized plate numbers are unique
  per tenant. Use `disable` to block an available plate and `enable` to
  restore it. Open loans and pending reservations prevent disabling.
- GET `/service?vehicle=<id>` returns `stock` for plate managers with
  status `available`, `reserved`, `issued` or `disabled`. Only available
  plates may be issued as direct loans because these have no fixed end.
- POST `/plates` with `{"vehicle":"<id>","plate":"B-06 123","trip":"T-17"}`
  returns HTTP 201 and a loan `id`. The optional reference accepts up to
  80 UTF-8 bytes. Spaces and hyphens are removed from the plate. The
  remaining 2–16 characters may be ASCII letters, German umlauts or
  digits and are stored in uppercase.
- POST `/plates/return` with `{"vehicle":"<id>","id":"<loan id>"}`
  closes only the specified open loan. Stale returns yield HTTP 409.
- GET `/service?vehicle=<id>` includes `plateManager` and `loans`.
  Only authorized managers receive loan data. The list includes at most
  25 entries, open first, followed by recent loans in issue order.

PostgreSQL permits one open loan per normalized plate and one per vehicle
within a tenant. A collision returns HTTP 409 without disclosing the
other vehicle. A return releases both keys and retains the loan history.

## Test drives

Choose a vehicle and check the calendar. The test drive form also appears
when part of the day is booked. Enter the destination organization, a
short trip reference, date and times in UTC. Use a booking code to avoid
storing driver details. The end time is exclusive. A 09:00–10:00 drive
allows another at 10:00. An ordinary assignment still blocks every minute
of every included day. Both use the same PostgreSQL exclusion constraint.

- POST `/drives` with `{"vehicle":"<id>","destination":"depot","reference":"T-18","date":"2028-07-14","begins":"09:00","until":"10:00"}`.
  Use a single UTC day, HH:MM and 1–80 UTF-8 bytes for the reference.
  The API accepts 24:00 as the end of day. Expired windows are rejected.
  Booking and cancellation use the same scopes as ordinary assignments.
  Include `"plate":"B-06 123"` to reserve a registered plate for the same
  window. This also requires `fleet.plates.manage`. Non-overlapping windows
  can share a plate. A conflict rejects the entire booking. Cancellation
  before handover releases both resources. Pending reservations expire
  at the end of the window. An open loan blocks new reservations until
  return, even if its scheduled window has ended.
- GET `/assignments` lists matching bookings. Readers without scheduling
  permission for both organizations see only the occupied calendar dates.
  Refresh during the window to issue a plate from the booking.
- POST `/drives/issue` with `{"vehicle":"<id>","destination":"depot","id":"<booking id>","plate":"B-06 123"}`.
  This requires scheduling permission and `fleet.plates.manage` on the
  vehicle. The server checks the current UTC window, locks the booking
  and links the new loan to it atomically. Use the reserved plate if
  selected. Otherwise supply a registered plate that is free during the
  window. The actual handover always requires explicit issue.
- Use the dealer plate return action to close the loan. The booking keeps
  its original time window and shows the returned status. Before issue,
  use `/cancel` to release the time slot. Once linked, a booking cannot be
  cancelled or used for another issue. Loan return is always explicit.

Schema 054 rebuilds the assignment exclusion constraint. Allow for a table
lock during migration and reapply the runtime grants before starting the app.
