-- PostgreSQL 17: direct relational references to one master record.
-- Required psql variables: tenant, object_id, object_kind (partner|product).
-- Run as trusted maintenance owner; fail rather than hide rows under RLS.
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL row_security = off;
SET LOCAL search_path = pg_catalog, public;
SELECT :'object_kind' IN ('partner','product') AND length(:'tenant') > 0 AND length(:'object_id') > 0 AS valid \gset
\if :valid
\else
  \echo Invalid object kind, tenant or ID
  SELECT 1/0;
\endif
SELECT CASE :'object_kind' WHEN 'partner' THEN 'crm_customers' ELSE 'pim_products' END AS target \gset
SELECT format('SELECT EXISTS (SELECT 1 FROM public.%I WHERE tenant=%L AND id=%L) AS found', :'target', :'tenant', :'object_id') \gexec
-- Discover direct foreign keys, including references added by later migrations.
-- Map each referencing column to its actual referenced column by ordinal.
WITH refs AS (
    SELECT c.oid, n.nspname, r.relname, c.conname,
           string_agg(format('s.%I = t.%I', a.attname, b.attname), ' AND ' ORDER BY k.ord) AS predicate
    FROM pg_constraint c
    JOIN pg_class r ON r.oid=c.conrelid
    JOIN pg_namespace n ON n.oid=r.relnamespace
    CROSS JOIN LATERAL unnest(c.conkey,c.confkey) WITH ORDINALITY AS k(src,dst,ord)
    JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=k.src
    JOIN pg_attribute b ON b.attrelid=c.confrelid AND b.attnum=k.dst
    WHERE c.contype='f' AND c.confrelid=to_regclass(format('public.%I', :'target'))
    GROUP BY c.oid,n.nspname,r.relname,c.conname
)
SELECT coalesce(string_agg(format(
    'SELECT %L AS referencing_table, %L AS foreign_key, count(*) AS references_found FROM %I.%I s JOIN public.%I t ON %s WHERE t.tenant=%L AND t.id=%L',
    nspname||'.'||relname, conname, nspname, relname, :'target', predicate, :'tenant', :'object_id'),
    ' UNION ALL ' ORDER BY nspname,relname,conname),
    'SELECT NULL::text AS referencing_table,NULL::text AS foreign_key,0::bigint AS references_found WHERE false') || ' ORDER BY 1,2' AS query
FROM refs \gexec
ROLLBACK;
