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

This is a new fleet workflow. It does not import historical data or
implement dealer plate lending and test drives.

## Deployment and permissions

Migrate PostgreSQL to 047 with the schema owner and reapply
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
