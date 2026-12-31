-- Run as schema owner AFTER current migrations (055) in the dedicated neko database.
-- Create neko_runtime LOGIN separately with a securely supplied password.
ALTER ROLE neko_runtime NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOBYPASSRLS;
GRANT USAGE ON SCHEMA public TO neko_runtime;
GRANT SELECT ON neko_schema_migrations TO neko_runtime;
GRANT SELECT, INSERT, UPDATE ON records, crm_customers, neko_outbox TO neko_runtime;
GRANT SELECT, INSERT ON audit_events, neko_event_receipts TO neko_runtime;
GRANT SELECT, INSERT, DELETE ON neko_module_disabled TO neko_runtime;
GRANT USAGE ON SEQUENCE audit_events_seq_seq TO neko_runtime;

GRANT SELECT, INSERT ON neko_notifications TO neko_runtime;
GRANT UPDATE(read_at) ON neko_notifications TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON neko_preferences TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON crm_partner_details TO neko_runtime;
GRANT SELECT, INSERT ON crm_marketing_events, crm_marketing_registrations TO neko_runtime;
GRANT SELECT, INSERT ON consumption_records TO neko_runtime;
GRANT SELECT, INSERT ON education_records TO neko_runtime;
GRANT SELECT, INSERT ON fleet_service TO neko_runtime;
GRANT UPDATE(outcome,completed,results) ON fleet_service TO neko_runtime;
GRANT SELECT, INSERT ON fleet_meters, fleet_meter_log TO neko_runtime;
GRANT UPDATE(reading,recorded) ON fleet_meters TO neko_runtime;
GRANT SELECT, INSERT ON fleet_vehicles, fleet_assignments TO neko_runtime;
GRANT UPDATE(cancelled,loan_id) ON fleet_assignments TO neko_runtime;
GRANT SELECT, INSERT ON fleet_plate_loans TO neko_runtime;
GRANT UPDATE(returned) ON fleet_plate_loans TO neko_runtime;
GRANT SELECT, INSERT, UPDATE(active) ON fleet_plate_stock TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON crm_partner_roles, crm_partner_links TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON crm_partner_finance TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON neko_number_ranges TO neko_runtime;

GRANT SELECT, INSERT ON neko_field_definitions TO neko_runtime;
GRANT SELECT, INSERT, UPDATE ON crm_custom_values TO neko_runtime;

GRANT SELECT, INSERT ON crm_partner_history TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON pim_products TO neko_runtime;

GRANT SELECT, INSERT ON pim_categories TO neko_runtime;
GRANT SELECT, INSERT ON pim_product_categories TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON pim_variants TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON pim_suppliers TO neko_runtime;

GRANT SELECT, INSERT, UPDATE ON pim_prices TO neko_runtime;

GRANT SELECT, INSERT ON pim_product_history TO neko_runtime;

GRANT SELECT, INSERT ON sales_orders, sales_order_lines TO neko_runtime;

GRANT UPDATE(status,version,cancellation_reason) ON sales_orders TO neko_runtime;

GRANT SELECT, INSERT ON sales_quotations, sales_quotation_lines TO neko_runtime;

GRANT UPDATE(status,version) ON sales_quotations TO neko_runtime;

GRANT SELECT, INSERT ON neko_tax_rates TO neko_runtime;

GRANT SELECT, INSERT ON sales_deliveries, sales_delivery_lines TO neko_runtime;

GRANT UPDATE(status,version,cancellation_reason) ON sales_deliveries TO neko_runtime;

GRANT SELECT, INSERT ON purchase_orders,purchase_order_lines TO neko_runtime;

GRANT UPDATE(status,version,cancellation_reason) ON purchase_orders TO neko_runtime;

GRANT SELECT, INSERT ON purchase_requisitions, purchase_requisition_lines TO neko_runtime;
GRANT UPDATE(status,version,reason) ON purchase_requisitions TO neko_runtime;

GRANT SELECT, INSERT ON purchase_rfqs, purchase_rfq_suppliers TO neko_runtime;

GRANT SELECT, INSERT ON purchase_supplier_quotes, purchase_supplier_quote_lines TO neko_runtime;

GRANT SELECT, INSERT ON purchase_receipts, purchase_receipt_lines TO neko_runtime;
GRANT UPDATE(status,version,cancellation_reason) ON purchase_receipts TO neko_runtime;

GRANT SELECT, INSERT ON inventory_warehouses, inventory_locations TO neko_runtime;

GRANT SELECT, INSERT ON inventory_movements TO neko_runtime;

REVOKE ALL ON inventory_balance_guard FROM neko_runtime;
REVOKE ALL ON inventory_delivery_reservations FROM neko_runtime;
GRANT SELECT, INSERT ON inventory_delivery_reservations TO neko_runtime;

-- Needed for SELECT FOR SHARE/UPDATE; migration 040 rejects actual mutation.
GRANT UPDATE(version) ON inventory_warehouses, inventory_locations TO neko_runtime;

GRANT SELECT, INSERT ON inventory_receipt_targets TO neko_runtime;

GRANT SELECT, INSERT ON inventory_shipment_targets TO neko_runtime;

GRANT SELECT, INSERT, DELETE ON neko_files TO neko_runtime;
GRANT UPDATE(scan_status,status,legal_hold,deleted_at,correction_reason,version) ON neko_files TO neko_runtime;
