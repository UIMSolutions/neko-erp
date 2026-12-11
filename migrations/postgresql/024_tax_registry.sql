CREATE TABLE neko_tax_rates (
 tenant TEXT NOT NULL, code TEXT NOT NULL CHECK(length(code) BETWEEN 1 AND 32),
 starts BIGINT NOT NULL CHECK(starts>=0 AND starts<=253402300799),
 rate_bps BIGINT NOT NULL CHECK(rate_bps BETWEEN 0 AND 10000),
 PRIMARY KEY(tenant,code,starts)
);
ALTER TABLE neko_tax_rates ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON neko_tax_rates USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
