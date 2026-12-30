CREATE TABLE consumption_records (
    tenant text NOT NULL,
    organization text NOT NULL CHECK (organization <> ''),
    period date NOT NULL CHECK (extract(day FROM period)=1),
    metric text NOT NULL CHECK (metric IN ('energy','water','fuel')),
    meter text NOT NULL CHECK (octet_length(meter) BETWEEN 1 AND 80),
    amount numeric(15,3) NOT NULL CHECK (amount >= 0 AND amount <> 'NaN'::numeric),
    PRIMARY KEY (tenant, organization, period, metric, meter)
);
ALTER TABLE consumption_records ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON consumption_records
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
