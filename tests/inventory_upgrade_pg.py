"""Exercise actual migration 039 backfill and rollback on a disposable DB.
Requires a PostgreSQL owner with CREATEDB. Never modifies the selected database.
"""
import os
import pathlib
import subprocess
import uuid

ROOT = pathlib.Path(__file__).resolve().parents[1]
MIGRATIONS = sorted((ROOT / 'migrations/postgresql').glob('*.sql'))
assert [int(p.name[:3]) for p in MIGRATIONS] == list(range(1, 41))


def main():
    if os.environ.get('NEKO_DISPOSABLE_TEST_DB') != '1':
        raise SystemExit('Disposable test server required')
    database = 'neko_upgrade_' + uuid.uuid4().hex
    env = dict(os.environ, PGDATABASE=database)

    def sql(statement, check=True):
        return subprocess.run(['psql', '-X', '-qAt', '-v', 'ON_ERROR_STOP=1',
                               '-v', 'VERBOSITY=verbose'], env=env, input=statement,
                              text=True, capture_output=True, check=check, timeout=90)

    def execute(statement):
        result = sql(statement, False)
        if result.returncode:
            raise RuntimeError(result.stderr)
        return result.stdout.strip()

    def migration(n):
        return MIGRATIONS[n - 1].read_text()

    subprocess.run(['createdb', '--maintenance-db=postgres', database], check=True, timeout=30)
    try:
        execute('BEGIN;\n' + '\n'.join(migration(i) for i in range(1, 39)) + '\nCOMMIT;')
        execute("""BEGIN;
        INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('upgrade','p','ART-1','Test','','goods','EA');
        INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES('upgrade','w','WH-1','Test','');
        INSERT INTO inventory_locations(tenant,id,number,warehouse_id,name,kind) VALUES('upgrade','l','LOC-1','w','Test','bin');
        INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created) VALUES
        ('upgrade','m1','SM-1','w','l','p','Test','EA',10,'initial',1),
        ('upgrade','m2','SM-2','w','l','p','Test','EA',-12,'legacy debit',2);
        COMMIT;""")
        rejected = sql('BEGIN;\n' + migration(39) + '\nCOMMIT;', False)
        assert rejected.returncode != 0 and '23514' in rejected.stderr, rejected.stderr
        assert execute("SELECT to_regclass('public.inventory_balance_guard') IS NULL;") == 't'
        assert execute("SELECT count(*) FROM information_schema.columns WHERE table_name='inventory_movements' AND column_name='request_key';") == '0'
        assert execute('SELECT sum(quantity) FROM inventory_movements;') == '-2'
        # Repair is a fixture-only adjustment before the append-only migration.
        execute("UPDATE inventory_movements SET quantity=-3 WHERE id='m2';")
        execute('BEGIN;\n' + migration(39) + '\n' + migration(40) + '\nCOMMIT;')
        assert execute('SELECT quantity FROM inventory_balance_guard;') == '7'
        assert execute('SELECT count(*) FROM inventory_movements;') == '2'
        execute("""BEGIN; SELECT set_config('neko.tenant_id','upgrade',true);
        INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created)
        VALUES('upgrade','m3','SM-3','w','l','p','Test','EA',-7,'debit',3); COMMIT;""")
        assert execute('SELECT quantity FROM inventory_balance_guard;') == '0'
        assert execute('SELECT sum(quantity) FROM inventory_movements;') == '0'
        print('Inventory upgrade PostgreSQL: failed migration rollback, legacy backfill and zero balance passed')
    finally:
        subprocess.run(['dropdb', '--maintenance-db=postgres', database], check=True, timeout=30)


if __name__ == '__main__':
    main()
