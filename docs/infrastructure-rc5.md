# RC5 – Infrastructure & Concurrency

Development candidate, not a production release. vibe-d is pinned to exactly 0.10.7.

## Connection leases
The PostgreSQL adapter owns a bounded lazy pool, default 4, configurable with NEKO_PG_POOL_SIZE (1–32). The worker has a separate pool of one. A transaction pins a connection to its current D Fiber; nested transactions are rejected. Standalone queries borrow and return a connection. The adapter is thread-affine (not a general thread-safe pool); access from a foreign OS thread fails. Application callbacks must be synchronous and must not yield or perform external I/O. Pool exhaustion fails immediately; no queue. libpq remains synchronous and can block the event loop. This is not a throughput or multi-instance guarantee.

On return, require CONNECTION_OK and PQTRANS_IDLE, run DISCARD ALL outside the transaction, and discard connections if cleanup fails. A future acquisition may open a replacement. No failed command or transaction is replayed automatically, especially if COMMIT outcome is unknown. A swallowed SQL error leaves an aborted transaction; check PQtransactionStatus before COMMIT and check command tag after COMMIT. Rollback on exceptions/errors. Existing scopedQuery sets the local tenant per query. Global catalog provisioning legitimately changes the local context inside a transaction; unscoped SQL must never be used for tenant data. Database role setup from RC2 remains mandatory for RLS.

## Sessions
30-minute inactivity limit using monotonic time, plus existing eight-hour absolute expiry. Only successful context checks refresh activity. Automated authenticated browser polling (notifications) counts as activity: this is API inactivity, not human interaction. Sessions are still in memory and instance-local. No schema change.

## Validation
`tests/pool.d` tests separate leases, bounded capacity, local tenant isolation, cleanup and rejection of aborted/nested transactions using an actual disposable PostgreSQL server. CI compiles and runs it separately. The test deliberately yields to verify fiber lease separation, which is not supported in application callbacks. Run:

```sh
ldc2 -Isource tests/pool.d source/neko/persistence/adapters/postgres.d source/neko/persistence/application/ports.d -L-lpq -of=/tmp/neko-pool-test
NEKO_PG_DSN='host=127.0.0.1 dbname=neko_test user=neko connect_timeout=5' /tmp/neko-pool-test
```

Not yet implemented: optimistic locking, persistent sessions, async libpq/worker thread dispatch, distributed authorization transactions, pool metrics, HTTP-level mapping of pool exhaustion to 503, connection recovery during a request. No migration from RC4. D compilation, DUB resolution and PostgreSQL runtime tests are release gates.
