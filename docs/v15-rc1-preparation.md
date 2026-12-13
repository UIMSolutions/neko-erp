# v1.5 Dev4.6.7 — RC1 preparation

Basis: Dev4.6.3 archive and local test corrections through Dev4.6.6. No D application or schema changes (044). The user-provided 13 December 2026 log reports successful isolated Podman inventory HTTP tests including receipt replay/rollback, reservation, cancellation, dispatch and ledger consistency, and resource cleanup. This is evidence for the user's tested installation, not a fresh native run of this consolidated archive.

## Local isolated check

Requires Python 3, Podman or Docker and host PostgreSQL client `psql`. From the extracted root:

```sh
set -o pipefail
NEKO_CONTAINER_ENGINE=podman python3 scripts/test-container-local.py 2>&1 | tee neko-integration-test.log
```

The script uses fresh named resources, random credentials and dynamic loopback-only HTTP/SQL ports. No existing Compose project is stopped. HTTP clients require explicit `NEKO_TEST_BASE_URL` and `NEKO_DISPOSABLE_TEST_DB=1`. These flags are safeguards, not proof that a manually supplied target is disposable. Never point tests at existing business data. Error logs may contain temporary credentials; redact before sharing.

Native CI integration and container smoke explicitly configure their own fixed port. Native administrator recovery runs on the separate CI PostgreSQL database and requires port 8080 free; never run it against the existing ERP database. Full CI, native recovery, restricted runtime, migration upgrade and backup/restore remain release gates. No RC1 tag yet.
