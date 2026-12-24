# Dateiablage / File storage (schema 045)

PostgreSQL only. With SQLite the API answers `409 postgres_required`.

## Scope
Files are attached to business partners, products, sales orders and purchase orders. A file has no rights of its own: reading needs the read permission of its record, writing needs `crm.customers.update`, `pim.products.update`, `sales.orders.create` or `purchase.orders.create`. Archived records accept no changes. `files.hold.manage` sets and releases a legal hold. Built-in administrators have all of these.

In the web interface, open the attachments of a record in the right sidebar (button "Anhänge" / "Attachments").

## API
| Request | Purpose |
|---|---|
| `GET /api/v1/files?ownerType=&ownerId=` | List with permitted actions |
| `POST /api/v1/files?ownerType=&ownerId=&name=` | Upload; the body is the file itself, not a form |
| `POST /api/v1/files/ticket` `{id}` | Single-use download ticket, valid for 60 seconds |
| `GET /api/v1/files/content?ticket=` | Download; rights are checked again |
| `POST /api/v1/files/delete`, `/restore` `{id,version}` | Soft delete (with `reason` for a correction) and restore |
| `POST /api/v1/files/hold` `{id,version,hold}` | Legal hold |

Owner types: `crm.partner`, `pim.product`, `sales.order`, `purchase.order`. Records the user may not see answer 404, like missing ones. Allowed types: PDF, PNG, JPEG, TXT, CSV, DOCX, XLSX; the content must match the extension. DOCX and XLSX are recognized as ZIP containers only.

## Configuration
| Variable | Default | Meaning |
|---|---|---|
| `NEKO_FILES_ROOT` | `data/files` (image: `/data/files`) | Content directory; must be persistent |
| `NEKO_FILES_MAX_MB` | 25 | Maximum file size |
| `NEKO_FILES_QUOTA_MB` | 10240 | Storage per tenant, including deleted files |
| `NEKO_FILES_RESTORE_DAYS` | 30 | Time until a deleted file is purged |
| `NEKO_FILES_CORRECTION_HOURS` | 24 | Window for removing mistaken uploads |
| `NEKO_CLAMD` | empty | ClamAV daemon as `host:port` |
| `NEKO_FILES_ALLOW_UNSCANNED` | 0 | `1` permits downloads without a scanner |
| `NEKO_RETENTION_LETTER_YEARS`, `_VOUCHER_YEARS`, `_BOOKS_YEARS` | 6, 8, 10 | Statutory periods |

**Without a scanner and without `NEKO_FILES_ALLOW_UNSCANNED=1`, files can be uploaded but not downloaded.** With a scanner, infected uploads are refused. If the scanner is unreachable, the file is stored but blocked, and the scan is retried hourly. The daemon's `StreamMaxLength` must be at least the maximum file size.

## Retention
Attachments of sales and purchase orders are treated as business letters: 6 years from the end of the calendar year of the order. Until then nobody can delete them, including administrators.

Exception for mistakes: within 24 hours of the upload (`NEKO_FILES_CORRECTION_HOURS`, 0 disables, at most 168), a user with write permission can delete such a file by giving a reason of 3 to 500 characters. The reason is stored in the audit log as the outcome of `file.corrected:<id>`. A legal hold still prevents this. The file can be restored for 30 days and is then purged. The exception is meant only for files that never belonged to the order.

Partner and product attachments have no period. The voucher and books classes exist but no record type uses them yet. The tax or legal department must confirm periods and assignment before productive use.

## Operation
- Upgrade: back up, apply migration 045 as schema owner, run `scripts/postgres-runtime-grants.sql` again, restart.
- Back up database and content directory together.
- JSON requests are limited to 2 MiB as before, but now need a `Content-Length` header; the server-wide limit is the file size plus 1 MiB.
- An hourly job purges expired deletions and retries scans. Daily, content older than 24 hours without metadata is moved to `<root>/.orphans/`. It is never deleted automatically, because a wrong or restored database would otherwise erase the store. Review and empty that directory manually.
- One server instance only: tickets are held in memory, like sessions.
- The audit log contains `file.uploaded:<id>`, `downloaded`, `deleted`, `corrected`, `restored`, `hold_set`, `hold_released` and `purged`.

## Not included yet
File versions, folders and the file workspace, a storage administration screen with a retention review list, range requests, attachments of further document types.

## Tests
`tests/files_http.py` (native, disposable database), `tests/attachments_workspace.js`, and unit tests in `source/neko/files/`.
