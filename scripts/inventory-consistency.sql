-- Read-only, all-tenant verification. Run as trusted migration owner.
-- One statement snapshot; no repairs or ledger mutations.
WITH ledger AS (
 SELECT tenant,warehouse_id,location_id,product,SUM(quantity) AS quantity
 FROM inventory_movements GROUP BY tenant,warehouse_id,location_id,product
), mismatches AS (
 SELECT 1 FROM ledger l FULL OUTER JOIN inventory_balance_guard g
 USING (tenant,warehouse_id,location_id,product)
 WHERE l.quantity IS NULL OR g.quantity IS NULL OR l.quantity <> g.quantity OR l.quantity < 0
)
SELECT count(*) FROM mismatches;
