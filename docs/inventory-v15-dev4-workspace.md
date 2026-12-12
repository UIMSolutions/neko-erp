# Dev4.5.1 – Delivery reservation workspace

The delivery workspace now loads visible warehouses and products when reservation permissions are present. Select an active warehouse in the order organization and an active non-zone storage location. Reserve and release sends one target per non-service delivery line. This UI intentionally uses a shared location for all stock lines; the API supports individual locations. Missing or inactive products prevent reservation. The backend remains authoritative for permissions, product kind, stock and concurrency. Manual release remains explicitly labeled and confirmed for existing workflows. Shipment confirmation is not proof of completed stock posting. Context guidance is available in the secondary sidebar.

No new migration; schema remains 044. Existing volumes must be preserved. Native compilation, PostgreSQL and browser integration need verification. Administrative password recovery is not included.
