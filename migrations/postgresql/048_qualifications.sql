CREATE TABLE education_records (
    tenant text NOT NULL,
    organization text NOT NULL CHECK (organization <> ''),
    person_ref text NOT NULL CHECK (octet_length(person_ref) BETWEEN 1 AND 64),
    qualification text NOT NULL CHECK (octet_length(qualification) BETWEEN 1 AND 160),
    certificate text NOT NULL CHECK (octet_length(certificate) BETWEEN 1 AND 80),
    starts date NOT NULL,
    ends date NOT NULL CHECK (ends >= starts),
    PRIMARY KEY (tenant,organization,person_ref,certificate)
);
ALTER TABLE education_records ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON education_records
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
