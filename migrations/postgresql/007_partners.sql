ALTER TABLE crm_customers ADD COLUMN partner_kind TEXT NOT NULL DEFAULT 'organization' CHECK(partner_kind IN ('person','organization'));
ALTER TABLE crm_customers ADD COLUMN partner_role TEXT NOT NULL DEFAULT 'customer' CHECK(partner_role IN ('customer','supplier','both','prospect'));
ALTER TABLE crm_customers ADD COLUMN version BIGINT NOT NULL DEFAULT 1 CHECK(version>0);
