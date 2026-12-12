"""Exercise the actual 038 -> 044 scripts on isolated disposable databases."""
import os, pathlib, subprocess, uuid, argparse

ROOT = pathlib.Path(__file__).resolve().parents[1]
MIG = ROOT / 'migrations/postgresql'
if os.environ.get('NEKO_DISPOSABLE_TEST_DB') != '1':
    raise SystemExit('Disposable PostgreSQL server required')

def run(args, **kw):
    return subprocess.run(args, check=True, timeout=60, **kw)

def sql(db, statement, check=True):
    return subprocess.run(['psql', '-X', '-qAt', '-v', 'ON_ERROR_STOP=1', '-v', 'VERBOSITY=verbose', '-d', db],
                          input=statement, text=True, capture_output=True, check=check, timeout=60)

def migration(n):
    return next(MIG.glob(f'{n:03d}_*.sql')).read_text()

parser = argparse.ArgumentParser()
parser.add_argument("--runner", type=pathlib.Path, help="compiled production migration runner test")
args = parser.parse_args()
for invalid in (False, True):
    db = 'neko_inv_upgrade_' + uuid.uuid4().hex
    run(['createdb', '--maintenance-db=postgres', db])
    try:
        # Use the actual historical schema scripts, not a mock inventory schema.
        sql(db, 'BEGIN;\n' + '\n'.join(migration(n) for n in range(1,39)) + '\nCOMMIT;')
        fixture = """
INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('t','p','ART-1','Part','','goods','EA');
INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES('t','w','WH-1','Warehouse','');
INSERT INTO inventory_locations(tenant,id,number,warehouse_id,name,kind) VALUES('t','l','LOC-1','w','Bin','bin');
INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created)
VALUES('t','m1','SM-1','w','l','p','Part','EA',10,'initial',1),('t','m2','SM-2','w','l','p','Part','EA',%s,'withdrawal',2);
""" % (-11 if invalid else -4)
        sql(db, fixture)
        if args.runner:
            sql(db, "CREATE TABLE neko_schema_migrations(version integer PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now()); INSERT INTO neko_schema_migrations(version) SELECT generate_series(1,38);")
            run([str(args.runner.resolve()), 'invalid' if invalid else 'valid'],
                env=dict(os.environ, PGDATABASE=db), cwd=ROOT)
            result = None
        else:
            result = sql(db, 'BEGIN;\n'+'\n'.join(migration(n) for n in range(39,45))+'\nCOMMIT;', check=False)
        if invalid:
            if result is not None:
                assert result.returncode == 3 and "23514" in result.stderr, (result.returncode,result.stderr)
            assert sql(db,"SELECT to_regclass('public.inventory_balance_guard') IS NULL; SELECT count(*) FROM inventory_movements;").stdout.splitlines() == ['t','2']
            assert sql(db,"SELECT count(*) FROM information_schema.columns WHERE table_name='inventory_movements' AND column_name='request_key';").stdout.strip() == '0'
        else:
            if result is not None:
                assert result.returncode == 0, result.stderr
            assert sql(db,'SELECT quantity FROM inventory_balance_guard; SELECT count(*) FROM inventory_movements;').stdout.splitlines() == ['6','2']
            assert sql(db,"SELECT count(*) FROM inventory_receipt_targets; SELECT count(*) FROM inventory_delivery_reservations; SELECT count(*) FROM inventory_shipment_targets; SELECT reserved FROM inventory_balance_guard;").stdout.splitlines() == ['0','0','0','0']
            assert sql(db,(ROOT/'scripts/inventory-consistency.sql').read_text()).stdout.strip() == '0'
            assert sql(db,"BEGIN; SELECT set_config('neko.tenant_id','t',true); INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created) VALUES('t','m3','SM-3','w','l','p','Part','EA',-7,'test',3); COMMIT;",False).returncode == 3
            assert sql(db,'SELECT quantity FROM inventory_balance_guard; SELECT count(*) FROM inventory_movements;').stdout.splitlines() == ['6','2']
    finally:
        run(['dropdb','--maintenance-db=postgres',db])
print('inventory upgrade: valid backfill, rejected negative legacy data, rollback and post-upgrade guard passed')
