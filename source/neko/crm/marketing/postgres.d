// SPDX-License-Identifier: Apache-2.0
module neko.crm.marketing.postgres;

import neko.crm.marketing.service;
import neko.persistence.adapters.postgres : Postgres;

final class PostgresMarketing : MarketingStore {
    private Postgres db;
    this(Postgres db) { this.db = db; }

    MarketingEvent[] list(string tenant) {
        MarketingEvent[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT id,organization,title,to_char(event_date,'YYYY-MM-DD')
                FROM crm_marketing_events WHERE tenant=$1 ORDER BY event_date,id`, [tenant]))
            rows ~= MarketingEvent(r[0],r[1],r[2],r[3]);
        return rows;
    }

    void create(string tenant, MarketingEvent item) {
        db.scopedQuery(tenant, `INSERT INTO crm_marketing_events(tenant,id,organization,title,event_date)
            VALUES ($1,$2,$3,$4,$5::date) RETURNING id`, [tenant,item.id,item.organization,item.title,item.date]);
    }

    string[] participants(string tenant, string eventId) {
        string[] result;
        foreach (r; db.scopedQuery(tenant, `SELECT customer_id FROM crm_marketing_registrations
                WHERE tenant=$1 AND event_id=$2 ORDER BY customer_id`, [tenant,eventId]))
            result ~= r[0];
        return result;
    }

    bool register(string tenant, string eventId, string customer) {
        return db.scopedQuery(tenant, `INSERT INTO crm_marketing_registrations(tenant,event_id,customer_id)
            SELECT e.tenant,e.id,c.id FROM crm_marketing_events e
            JOIN crm_customers c ON c.tenant=e.tenant AND c.organization=e.organization
            WHERE e.tenant=$1 AND e.id=$2 AND c.id=$3 AND c.status='active'
              AND c.partner_role IN ('customer','both')
            ON CONFLICT DO NOTHING RETURNING customer_id`, [tenant,eventId,customer]).length == 1;
    }
}
