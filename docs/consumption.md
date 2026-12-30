# Monthly consumption

Open `/apps/sustainability` and select **Consumption** under Inventory
and logistics. Enter the amount consumed during a calendar month for one
meter or reporting point. For cumulative meters, calculate the difference
between readings first. The web form accepts a decimal comma or point.
Do not enter thousands separators.

| Metric | Unit | Example monthly value |
| --- | --- | --- |
| energy | kWh | 450.250 |
| water | m³ | 7.600 |
| fuel | L | 83.000 |

The overview groups meters by month, organization and metric. Filter by
year or organization and expand the detail section to see individual
values. A dash means no value was reported. Zero is an explicit reading.
The newest month comes first. This view does not estimate emissions.

## Deployment and access

Apply PostgreSQL migration 049 as the schema owner and refresh
`scripts/postgres-runtime-grants.sql`. SQLite returns HTTP 409.
The tenant module is `sustainability`. Grant `sustainability.records.read`
for viewing and additionally `sustainability.records.create` for recording
values in the same active organization. Records are append-only. Check
the meter and period before saving. There is no correction workflow yet.

## API

POST `/api/v1/sustainability/records` with a JSON object.

```json
{"organization":"depot","period":"2026-12","metric":"water","meter":"M1","amount":"7.6"}
```

Use a nonnegative decimal string with at most 12 integer digits and
three decimal places. Units are fixed by metric. A supplied unit must
match exactly. The trimmed meter identifier is case-sensitive and limited
to 80 UTF-8 bytes. Duplicates for one tenant, organization, month, metric
and meter return 409. Invalid values return 422.

GET the same endpoint for writable organizations and visible items.
Each row contains the meter amount, unit and the exact monthlyTotal for
its group. Use that total once per group. Summing the repeated totals
would double count consumption.

Use tests/consumption_http.py on disposable instances. The optional
tests/consumption_browser.py exercises the PostgreSQL UI with Chromium.
