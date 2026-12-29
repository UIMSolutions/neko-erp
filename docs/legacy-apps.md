# Historical UIM application links

Each link opens the normal Neko ERP login. The server accepts an optional final slash. After sign-in the client selects an existing page only if it appears in the current tenant's contributions and passes the workspace permission check. Otherwise it opens the dashboard. The link is consumed on login. Query parameters cannot specify a page, tenant or action.

| Link | Destination | Scope |
| --- | --- | --- |
| /apps/inventories | Stock | Inventory balances |
| /apps/scm | Purchase orders | Purchasing entry point within supply chain management |
| /apps/commerce | Sales orders | Sales entry point |
| /apps/retail | Help | No dedicated point-of-sale page |
| /apps/operations | Help | No unique operations workspace |
| /apps/hcm | Help | User administration is separate from HR |
| /apps/timesheet | Help | No time-entry workspace |

Help lists the functions available to the signed-in user. The three business pages require PostgreSQL for their backing services. The links reuse existing APIs and access checks. The seven source applications provided placeholder index views. No business records, schema changes or additional domain models are included.

Run `bash scripts/validate-portable.sh` for navigation tests. The disposable integration suite runs `tests/erp_entry_links.py` against all 14 paths and compares their login HTML and browser protections to the root page.
