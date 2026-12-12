# Dev2 RC12 — PostgreSQL backup client fix

CI run 132326834740 (2026-12-12): native tests/build, SQLite and PostgreSQL HTTP integration, Docker build, restricted runtime, historical migration tests and inventory consistency reached successfully. Restore drill failed before dumping: server 17.12, pg_dump 16.16. Container runtime smoke was not reached.

CI now installs postgresql-client-17, using PGDG for Ubuntu Noble if necessary, and prepends its binary directory via GITHUB_PATH. The disposable restore drill requires pg_dump and pg_restore to have the server's major version (a deliberately conservative compatibility policy). The new portable test invokes the actual shell guard with fake tools; it does not perform a real backup. No schema or business/API changes; vibe.d remains pinned at 0.10.7.

Native RC12 CI, restore and container smoke remain release gates. Run Kernel validation again; do not treat this candidate as production-approved.
