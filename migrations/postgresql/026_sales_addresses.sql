ALTER TABLE sales_orders ADD COLUMN issuer TEXT NOT NULL DEFAULT '' CHECK(octet_length(issuer)<=1000);
ALTER TABLE sales_orders ADD COLUMN billing_address TEXT NOT NULL DEFAULT '' CHECK(octet_length(billing_address)<=1000);
ALTER TABLE sales_orders ADD COLUMN shipping_address TEXT NOT NULL DEFAULT '' CHECK(octet_length(shipping_address)<=1000);
ALTER TABLE sales_quotations ADD COLUMN issuer TEXT NOT NULL DEFAULT '' CHECK(octet_length(issuer)<=1000);
ALTER TABLE sales_quotations ADD COLUMN billing_address TEXT NOT NULL DEFAULT '' CHECK(octet_length(billing_address)<=1000);
ALTER TABLE sales_quotations ADD COLUMN shipping_address TEXT NOT NULL DEFAULT '' CHECK(octet_length(shipping_address)<=1000);
