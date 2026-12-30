# Historical UIM application links

Each link opens the normal Neko ERP login. The server accepts an optional final slash. After sign-in the client selects an existing page only if it appears in the current tenant's contributions and passes the workspace permission check. Otherwise it opens the dashboard. The link is consumed on login. Query parameters cannot specify a page, tenant or action.

| Link | Destination | Scope |
| --- | --- | --- |
| /apps/sustainability | Consumption | [Monthly energy, water and fuel use](consumption.md) |
| /apps/educations | Qualifications | [Training certificates and expiry overview](education.md) |
| /apps/automotive | Fleet | [Vehicle records and organization assignments](fleet.md) |
| /apps/marketing | Events | CRM event management and customer registration |
| /apps/pim | Products | New product information management shortcut |
| /apps/inventories | Stock | Inventory balances |
| /apps/scm | Purchase orders | Purchasing entry point within supply chain management |
| /apps/commerce | Sales orders | Sales entry point |
| /apps/retail | Help | No dedicated point-of-sale page |
| /apps/operations | Help | No unique operations workspace |
| /apps/hcm | Help | User administration is separate from HR |
| /apps/timesheet | Help | No time-entry workspace |

Help lists the functions available to the signed-in user. Inventory, purchasing and sales require PostgreSQL for their backing services. The links reuse existing APIs and access checks. Several historical mounts had placeholder views. The PIM template had no specific route, so the new shortcut uses the existing products page and its `pim.products.read` permission. The marketing page uses [CRM events](marketing.md) from schema 046. No legacy records are imported.

Run `bash scripts/validate-portable.sh` for navigation tests. The disposable integration suite runs `tests/erp_entry_links.py` against all 24 paths and compares their login HTML and browser protections to the root page.
