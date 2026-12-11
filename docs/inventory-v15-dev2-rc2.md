# Dev2 RC2 – validation and regression fixes

Schema 040, exact vibe-d manifest dependency 0.10.7. No new business features.

- Validate required identifiers on stock balance and location reads before SQL binding; return HTTP 422 for invalid IDs. Added D unit and HTTP cases.
- Native upgrade regression creates a randomly named disposable database, applies migrations 001–038, verifies that 039 rolls back on negative legacy stock, then tests valid backfill and migration 040. CI runs this test with owner credentials. It is not a production repair tool.
- HTTP smoke requests have a 20-second timeout; CI has a 60-minute job timeout.

Native compiler, DUB, PostgreSQL and Docker unavailable; package installation attempt could not reach configured repositories. Native tests, including the new upgrade and HTTP tests, have not run. See portable log for actual execution; a timed-out suite is not a pass. No production release approval. Dev3 remains deferred.
