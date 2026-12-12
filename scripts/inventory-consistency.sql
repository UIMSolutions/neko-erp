-- Read-only, all-tenant verification. Run as trusted migration owner.
-- One statement snapshot; no repairs or ledger mutations.
WITH ledger AS (
 SELECT tenant,warehouse_id,location_id,product,SUM(quantity) AS quantity
 FROM inventory_movements GROUP BY tenant,warehouse_id,location_id,product
), reservations AS (
 SELECT tenant,warehouse_id,location_id,product,SUM(quantity) AS reserved
 FROM inventory_delivery_reservations WHERE state='active'
 GROUP BY tenant,warehouse_id,location_id,product
), mismatches AS (
 SELECT 1 FROM ledger l FULL OUTER JOIN inventory_balance_guard g
 USING (tenant,warehouse_id,location_id,product)
 WHERE l.quantity IS NULL OR g.quantity IS NULL OR l.quantity <> g.quantity OR l.quantity < 0
 UNION ALL
 SELECT 1 FROM reservations r FULL OUTER JOIN inventory_balance_guard g
 USING (tenant,warehouse_id,location_id,product)
 WHERE g.reserved IS NULL OR COALESCE(r.reserved,0) <> g.reserved
    OR g.reserved < 0 OR g.reserved > g.quantity
 UNION ALL
 SELECT 1 FROM inventory_delivery_reservations r
 LEFT JOIN inventory_movements m ON m.tenant=r.tenant AND m.delivery_id=r.delivery_id AND m.delivery_line=r.line_no
 WHERE (r.state='consumed' AND (m.id IS NULL OR m.quantity<>-r.quantity OR m.product<>r.product OR m.warehouse_id<>r.warehouse_id OR m.location_id<>r.location_id))
    OR (r.state<>'consumed' AND m.id IS NOT NULL)
)
SELECT count(*) FROM mismatches;
