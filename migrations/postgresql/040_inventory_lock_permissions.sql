-- Row locks require UPDATE privilege on at least one column. The runtime
-- grants script grants version only; these masters remain immutable.
CREATE FUNCTION inventory_reject_master_mutation() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 RAISE EXCEPTION 'inventory master is immutable' USING ERRCODE='55000';
END $$;
CREATE TRIGGER inventory_warehouse_immutable BEFORE UPDATE OR DELETE ON inventory_warehouses
FOR EACH ROW EXECUTE FUNCTION inventory_reject_master_mutation();
CREATE TRIGGER inventory_location_immutable BEFORE UPDATE OR DELETE ON inventory_locations
FOR EACH ROW EXECUTE FUNCTION inventory_reject_master_mutation();
