CREATE TABLE pim_categories (
 tenant TEXT NOT NULL, id TEXT NOT NULL, parent TEXT,
 label_de TEXT NOT NULL CHECK(length(label_de) BETWEEN 1 AND 120),
 label_en TEXT NOT NULL CHECK(length(label_en) BETWEEN 1 AND 120),
 PRIMARY KEY(tenant,id), FOREIGN KEY(tenant,parent) REFERENCES pim_categories(tenant,id),
 CHECK(parent IS NULL OR parent<>id)
);
CREATE TABLE pim_product_categories (
 tenant TEXT NOT NULL, product TEXT NOT NULL, category TEXT NOT NULL,
 PRIMARY KEY(tenant,product,category),
 FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id),
 FOREIGN KEY(tenant,category) REFERENCES pim_categories(tenant,id)
);
CREATE INDEX pim_categories_parent ON pim_categories(tenant,parent);
ALTER TABLE pim_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE pim_product_categories ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON pim_categories USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON pim_product_categories USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
