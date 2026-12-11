# RC7 recovery procedures

## SQLite

Use `python3 scripts/sqlite-backup.py /path/live.sqlite3 /secure/new-snapshot.sqlite3`.
The SQLite backup API captures a consistent committed snapshot, including committed WAL data. The destination must not exist; mode 0600, integrity_check and file fsync are applied. Keep backups encrypted and outside the application host. Do not copy only the live main file while WAL is active.

Restore into a new path using the same script with the snapshot as source. Stop the application before switching NEKO_DB to the restored file. Keep the old database and its sidecars untouched. Run readiness and authenticated checks before resuming traffic. Sessions are not persisted.

## PostgreSQL

Use an authorized backup role with access to all rows (not the restricted RLS runtime role). Store connection credentials using a protected pgpass file. Use a protected directory and `umask 077; pg_dump --format=custom --file=neko.dump neko`. Never overwrite the live database with an unvalidated restore. Roles and cluster-wide objects are not included; provision them separately. Restore into an empty new database using `pg_restore --exit-on-error --dbname=NEW_DB neko.dump` and verify migration versions, application permissions, tenant isolation, data and audit counts before switching the application. Retain the old database until acceptance. Restore drills must be run on disposable infrastructure, with writes stopped for count comparison. `scripts/postgres-restore-drill.sh` is a CI drill, not an automated production recovery tool. It compares counts and schema versions, not row-level equality or a full recovery SLA.

Backups contain credential hashes and business data; restrict access, encrypt at rest and define retention. No automated backup scheduling or key management is included.
