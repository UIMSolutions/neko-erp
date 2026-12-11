CREATE TABLE pim_prices (
 tenant TEXT NOT NULL, product TEXT NOT NULL, id TEXT NOT NULL,
 kind TEXT NOT NULL CHECK(kind IN ('sales','purchase')),
 currency TEXT NOT NULL CHECK(currency IN ('EUR','USD','GBP','CHF')),
 amount_minor BIGINT NOT NULL CHECK(amount_minor BETWEEN 0 AND 1000000000000),
 minimum BIGINT NOT NULL CHECK(minimum BETWEEN 1 AND 1000000000),
 starts BIGINT NOT NULL CHECK(starts BETWEEN 0 AND 253402300799),
 ends BIGINT NOT NULL CHECK(ends BETWEEN 0 AND 253402300799 AND (ends=0 OR ends>starts)),
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,product,id), UNIQUE(tenant,product,kind,currency,minimum,starts),
 FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id)
);
ALTER TABLE pim_prices ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON pim_prices USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
