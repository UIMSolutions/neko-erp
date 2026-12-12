"""Actual adapter queries and portable equivalents of migration 041 constraints.
PostgreSQL triggers, deferred locking, RLS and D consumer require native CI.
"""
from goods_receipts_sql import db,root,args,reject
import re, sqlite3
migration=(root/'migrations/postgresql/041_inventory_receipts.sql').read_text()
for sql in (root/'migrations/postgresql/037_inventory_master.sql').read_text().split(';'):
    if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
db.execute('CREATE TABLE neko_outbox(tenant TEXT,id TEXT,failed_at TEXT,PRIMARY KEY(tenant,id))')
db.execute(re.search(r'CREATE TABLE inventory_receipt_targets \(.*?\);',migration,re.S)[0])
# SQLite cannot add table constraints after CREATE TABLE. Rebuild using actual DDL.
ledger=re.search(r'CREATE TABLE inventory_movements \(.*?\);',(root/'migrations/postgresql/038_inventory_ledger.sql').read_text(),re.S)[0]
ledger=ledger.replace('PRIMARY KEY(tenant,id)', '''receipt_id TEXT,receipt_line INTEGER,
 CHECK ((receipt_id IS NULL AND receipt_line IS NULL) OR (receipt_id IS NOT NULL AND receipt_line IS NOT NULL AND quantity>0)),
 FOREIGN KEY(tenant,receipt_id,receipt_line) REFERENCES purchase_receipt_lines(tenant,receipt_id,line_no),
 FOREIGN KEY(tenant,receipt_id,warehouse_id,location_id) REFERENCES inventory_receipt_targets(tenant,receipt_id,warehouse_id,location_id),
 PRIMARY KEY(tenant,id)''')
db.execute(ledger)
db.execute(re.search(r'CREATE UNIQUE INDEX inventory_receipt_once .*?;',migration)[0])
consumer=(root/'source/neko/inventory/receiptconsumer.d').read_text()
purchase=(root/'source/neko/purchase/receipts/postgres.d').read_text()
insert=re.search(r'"(INSERT INTO inventory_movements.*?)"',consumer)[1]
link=re.search(r'"(INSERT INTO inventory_receipt_targets.*?)"',purchase)[1]
status=re.search(r'"(SELECT h.id,h.number,created.*?|SELECT h.id,h.number,h.created.*?)"',purchase)[1]
source=re.search(r'"(SELECT r.line_no,r.quantity,o.product.*?)"',consumer)[1]
prior=re.search(r'"(SELECT receipt_line,quantity,product.*?)"',consumer)[1]
def state(receipt):
    return next(row[6] for row in db.execute(status,args('a','o')) if row[0]==receipt)
def movement(id,receipt,line,quantity,loc='l',tenant='a'):
    db.execute(insert,args(tenant,id,'SM-'+id,'w',loc,'p','Bolt','EA',quantity,'Purchase receipt GR-1',4,receipt,line))
with db:
    for t in ('a','b'):
        db.execute("INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES(?,'w','WH-1','Warehouse','org')",(t,))
        for loc in ('l','other'):
            db.execute("INSERT INTO inventory_locations(tenant,id,number,warehouse_id,name,kind) VALUES(?,?,?,'w','Bin','bin')",(t,loc,'LOC-'+loc))
    # g is a posted legacy receipt, g4 is another posted receipt from the fixture.
    assert state('g')=='not_linked'
    db.execute(link,args('a','g4','w','l','evt','user','correlation'))
    db.execute("INSERT INTO neko_outbox VALUES('a','evt',NULL)")
assert state('g4')=='pending'
assert db.execute(source,args('a','g4')).fetchall()==[(1,40,'p','Bolt','EA')]
with db:db.execute("UPDATE neko_outbox SET failed_at='x' WHERE id='evt'")
assert state('g4')=='failed'
with db:db.execute("UPDATE neko_outbox SET failed_at=NULL WHERE id='evt'")
assert state('g4')=='pending'
# Deferred event FK rolls back a missing event; wrong tenant / target cannot link.
reject(link,('a','g','w','l','missing','user','correlation'))
assert db.execute("SELECT count(*) FROM inventory_receipt_targets WHERE receipt_id='g'").fetchone()==(0,)
for params in [('x','g4',2,1),('x','g4',1,-1),('x','g4',1,40,'other'),('x','g4',1,40,'l','b'),('x','g',1,60)]:
    try:
        with db:movement(*params)
    except sqlite3.IntegrityError:pass
    else:raise AssertionError(params)
try:
    with db:
        movement('rollback','g4',1,40)
        raise RuntimeError('abort')
except RuntimeError:pass
assert state('g4')=='pending'
with db:movement('first','g4',1,40)
assert state('g4')=='posted'
assert db.execute(prior,args('a','g4')).fetchall()==db.execute(source,args('a','g4')).fetchall()
try:
    with db:movement('duplicate','g4',1,40)
except sqlite3.IntegrityError:pass
else:raise AssertionError('duplicate accepted')
assert db.execute('SELECT sum(quantity) FROM inventory_movements').fetchone()==(40,)
assert db.execute(prior,args('b','g4')).fetchall()==[]
print('inventory receipt: target/event linkage, deferred FK, status, rollback, source snapshot, duplicate and tenant keys passed')
