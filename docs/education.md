# Training certificates

Open `/apps/educations` or select **Qualifications** in **My workspace**.
Select an active organization, enter an external personnel reference,
qualification, certificate number and both validity dates. No ERP account
is required for the holder. Use a stable reference from the personnel
system. The ERP does not verify the identity or certificate. Avoid names
and other personal details in free text.

The list sorts by end date and shows the UTC date of evaluation. Reload to
refresh. Both dates count. A future start takes precedence over expiry
warnings. A current certificate is marked as expiring when 0 to 30 days
remain. The following day after its end date it is expired. Filter by
status to review renewals. Each row represents one certificate, including
older certificates after renewal. The overview sends no notifications.

## Configuration

Apply PostgreSQL migration 048 and reapply
`scripts/postgres-runtime-grants.sql` as the owner. SQLite returns 409.
The tenant module is `education`. Restrict `education.records.read` to
authorized organizations. Creation also requires `education.records.create`
for the same organization. Readers see all records in their scope.
Records are append-only in this version. Set retention and correction
procedures before using real personnel data.

## API

GET `/api/v1/education/records` returns the evaluation date (asOf),
writable organizations and visible items with status future, valid,
expiring or expired. POST to the same endpoint with a JSON object.

```json
{"organization":"depot","person":"001","qualification":"First aid","certificate":"A1","starts":"2027-01-01","ends":"2028-12-31"}
```

Person, qualification and certificate are trimmed and limited to 64,
160 and 80 UTF-8 bytes respectively. Certificate numbers are case-sensitive
and unique per tenant, organization and person. Use a new number for a
renewal. Duplicate submissions return 409 and invalid dates return 422.

Run tests/education_http.py on disposable test instances. The optional
tests/education_browser.py exercises the PostgreSQL UI with Chromium.
