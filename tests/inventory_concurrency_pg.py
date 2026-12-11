"""Independent PostgreSQL sessions exercise the balance trigger under contention.
Run as migration owner with PG* variables on a disposable DB, after runtime grants.
Fixtures remain in the disposable DB because the ledger is immutable.
"""
import concurrent.futures, os, subprocess, threading, uuid
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
tenant='inventory-race-'+uuid.uuid4().hex

def sql(statement, check=True):
    return subprocess.run(['psql','-X','-qAt','-v','ON_ERROR_STOP=1','-v','VERBOSITY=verbose'],input=statement,text=True,capture_output=True,check=check,timeout=30)

scope=f"SELECT set_config('neko.tenant_id','{tenant}',true);"
columns='tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created'
def insert(id, quantity):
    return f"INSERT INTO inventory_movements({columns}) VALUES('{tenant}','{id}','SM-{id}','w','l','p','Test','EA',{quantity},'test',1);"

sql(f"""BEGIN; {scope}
INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('{tenant}','p','ART-test','Test','','goods','EA');
INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES('{tenant}','w','WH-test','Test','');
INSERT INTO inventory_locations(tenant,id,number,warehouse_id,name,kind) VALUES('{tenant}','l','LOC-test','w','Test','bin');
{insert('initial',10)} COMMIT;""")
barrier=threading.Barrier(2)
def race(id):
    barrier.wait(timeout=10)
    return sql(f"BEGIN; SET LOCAL ROLE neko_runtime; SET LOCAL lock_timeout='10s'; {scope} {insert(id,-7)} SELECT pg_sleep(1); COMMIT;",False)
with concurrent.futures.ThreadPoolExecutor(2) as pool:
    results=list(pool.map(race,['a','b']))
assert sorted(r.returncode for r in results)==[0,3],[(r.returncode,r.stderr) for r in results]
assert '23514' in next(r.stderr for r in results if r.returncode),[(r.returncode,r.stderr) for r in results]
result=sql(f"BEGIN; {scope} SELECT quantity FROM inventory_balance_guard WHERE tenant='{tenant}'; SELECT count(*),sum(quantity) FROM inventory_movements WHERE tenant='{tenant}'; ROLLBACK;")
assert result.stdout.strip().splitlines()[-2:]==['3','2|3'],result.stdout
print('inventory PostgreSQL concurrency: one committed debit, one constraint rejection, consistent journal and guard')
