# Dev4.6.1 – native recovery validation

The CI workflow now runs `tests/admin_recovery_pg.py` on a disposable migrated PostgreSQL database after the owner integration suite. It checks the original login, rejection of a too-short reset, login with the replacement, rejection of the old password, and restoration of the original password. The script starts and stops its own application processes. Never run this test against live data.

Portable SQL and renderer checks executed in batches; native execution remains pending. Schema remains 044.
