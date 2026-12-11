"""Execute actual report SQL against portable fixtures. IAM and PG RLS are not tested here."""
from deliveries_sql import db,root,args
import re
for sql in (root/'migrations/postgresql/022_sales_quotations.sql').read_text().split(';'):
 if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
for sql in (root/'migrations/postgresql/023_quotation_conversion.sql').read_text().split(';'):
 if sql.strip().startswith('ALTER TABLE sales_quotations ADD COLUMN'):db.execute(sql)
q=re.search(r'"(SELECT \'order\'.*?)"',(root/'source/neko/sales/reporting/postgres.d').read_text())[1]
def report(t):return db.execute(q,args(t)).fetchall()
assert report('a')==[('order','o','sales','released','EUR',597,0,0),('fulfillment','o','sales','released','EUR',0,0,0)]
assert report('b')==[('order','o','sales','cancelled','EUR',597,0,0)]
with db:
 db.execute("INSERT INTO sales_deliveries(tenant,id,number,order_id,created,shipping_address) VALUES('a','d4','DN-4','o',5,'')")
 db.execute("INSERT INTO sales_delivery_lines VALUES('a','d4','o',1,2)")
assert report('a')[-1][-2:]==(1,0)
with db:db.execute("UPDATE sales_deliveries SET status='shipped',version=3 WHERE tenant='a' AND id='d4'")
assert report('a')[-1][-2:]==(1,1)
with db:db.execute("INSERT INTO sales_quotations(tenant,id,number,organization,customer,customer_name,currency,created,total_minor,valid_until) VALUES('a','q','QT-1','sales','c','Buyer','USD',1,123,100)")
assert ('quotation','q','sales','draft','USD',123,0,0) in report('a')
assert len(report('b'))==1
print('sales reporting: tenant isolation, separate currencies and fulfillment states passed')
