ALTER TABLE sales_order_lines ADD COLUMN tax_code TEXT NOT NULL DEFAULT '' CHECK(length(tax_code)<=32);
ALTER TABLE sales_order_lines ADD COLUMN tax_starts BIGINT NOT NULL DEFAULT 0 CHECK(tax_starts>=0);
ALTER TABLE sales_order_lines ADD COLUMN tax_bps BIGINT NOT NULL DEFAULT 0 CHECK(tax_bps BETWEEN 0 AND 10000);
ALTER TABLE sales_order_lines ADD COLUMN discount_bps BIGINT NOT NULL DEFAULT 0 CHECK(discount_bps BETWEEN 0 AND 10000);
ALTER TABLE sales_quotation_lines ADD COLUMN tax_code TEXT NOT NULL DEFAULT '' CHECK(length(tax_code)<=32);
ALTER TABLE sales_quotation_lines ADD COLUMN tax_starts BIGINT NOT NULL DEFAULT 0 CHECK(tax_starts>=0);
ALTER TABLE sales_quotation_lines ADD COLUMN tax_bps BIGINT NOT NULL DEFAULT 0 CHECK(tax_bps BETWEEN 0 AND 10000);
ALTER TABLE sales_quotation_lines ADD COLUMN discount_bps BIGINT NOT NULL DEFAULT 0 CHECK(discount_bps BETWEEN 0 AND 10000);
