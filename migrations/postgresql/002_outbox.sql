-- Reserved for a future transactional event publisher; no dispatch in v0.8.
CREATE TABLE neko_outbox(id text PRIMARY KEY, tenant text NOT NULL, event_type text NOT NULL, payload jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), published_at timestamptz);
CREATE INDEX neko_outbox_pending ON neko_outbox(created_at,id) WHERE published_at IS NULL;
