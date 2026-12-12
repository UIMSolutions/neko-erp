# Dev4.4 – outbound shipment integration (candidate)

Reserved deliveries record an immutable shipment target and outbox event in the sales transition transaction. The dispatcher and worker consume the event transactionally, append one negative movement per reserved line, and release reserved quantity before reducing physical quantity. Failed handlers roll back all movements and reservation state; existing retry handling applies. Legacy unreserved deliveries remain document-only. Shipment status may precede ledger posting; the stock stays reserved until the consumer succeeds. No backfill is performed.

Migration 044 adds source keys, exact quantity and snapshot validation, and unique ledger links. Existing API compatibility is retained. The portable test is a model, not native PostgreSQL verification. Native D compilation, PostgreSQL concurrency/replay tests, browser validation and release approval remain required. Do not deploy as a validated release.
