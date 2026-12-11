CREATE TABLE crm_partner_finance (
 tenant TEXT NOT NULL, partner TEXT NOT NULL, id TEXT NOT NULL,
 kind TEXT NOT NULL CHECK(kind IN ('bank','tax','terms')),
 label TEXT NOT NULL CHECK(length(label) BETWEEN 1 AND 200),
 value TEXT NOT NULL CHECK(length(value) BETWEEN 1 AND 100), bic TEXT NOT NULL DEFAULT '',
 net_days BIGINT NOT NULL DEFAULT 0, discount_days BIGINT NOT NULL DEFAULT 0, discount_bps BIGINT NOT NULL DEFAULT 0,
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,partner,id), FOREIGN KEY(tenant,partner) REFERENCES crm_customers(tenant,id),
 CHECK((kind='terms' AND value IN ('transfer','direct_debit','cash') AND bic='' AND net_days BETWEEN 0 AND 365 AND discount_days BETWEEN 0 AND net_days AND discount_bps BETWEEN 0 AND 10000 AND ((discount_days=0)=(discount_bps=0))) OR (kind IN ('bank','tax') AND net_days=0 AND discount_days=0 AND discount_bps=0 AND (kind='bank' OR bic='')))
);
ALTER TABLE crm_partner_finance ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON crm_partner_finance USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
