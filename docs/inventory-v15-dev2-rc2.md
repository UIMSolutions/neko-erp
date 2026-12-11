# Dev2 RC2 — historical migration validation candidate

Schema 040 and exact vibe-d 0.10.7 unchanged. Added a disposable PostgreSQL test executing historical migrations 001–038, then 039–040 against valid and negative legacy inventory. It checks backfill, rollback of schema changes on invalid data, and rejection of post-upgrade negative stock. It uses isolated randomly named databases and drops them after testing. Requires a PostgreSQL owner with CREATEDB on a disposable server. It validates SQL migrations, not the D migration runner's upgrade path. CI now runs the test and explicitly checks container readiness after polling, with a 45-minute job timeout.

Local native tooling remains absent. Attempted apt-get update failed because deb.debian.org could not resolve. Native CI and the new PostgreSQL test have not been run here. Portable evidence is recorded alongside this file. No production approval; Dev3 deferred.
