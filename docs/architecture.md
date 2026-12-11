# Architekturentscheidungen

- ADR-001: Modularer Monolith; spätere Extraktion über stabile Modulverträge.
- ADR-002: Domäne und Anwendung bleiben frei von vibe.d. HTTP- und Speicheradapter werden im Composition Root injiziert.
- ADR-003: Tenant-Kontext wird später aus verifizierter Identität und Mitgliedschaft abgeleitet. Repository-Verträge verlangen bereits einen Tenant. Das ist noch keine Sicherheitsgrenze.
- ADR-004: PostgreSQL als Ziel; Tabellen mit tenant_id, zusammengesetzten Schlüsseln, RLS als zusätzliche Schutzschicht, Migrationen und Integrationstests. Transaktionen und Outbox gehören zur Infrastruktur.
- ADR-005: Domain Events innerhalb eines Moduls, versionierte Integration Events zwischen Modulen. Outbox, Idempotenz und Retry erst mit Persistenz umsetzen.
- ADR-006: Statische Registrierung in v0.1. Später Modulmanifest, Abhängigkeitsgraph, Lifecycle, Permission-Katalog und Migrationskoordination.

## Ausbau
1. Reproduzierbarer Build, CI, PostgreSQL-Adapter, Migrationen, Transaktionsport.
2. OIDC, Tenant-Mitgliedschaft, RBAC, Audit, Request-Limits und sichere Fehlerbehandlung.
3. Event-Verträge und transaktionale Outbox.
4. Sales, Inventory und Purchase als unabhängige Bounded Contexts.
5. Finance erst mit Dezimal-/Money-Modell, unveränderlichen Buchungen und fachlicher Prüfung.

## v0.3 changes
The tenant/session context replaces the fixed CRM demo tenant. IAM repository and credentials are outbound ports. SQLite stores tenant, user, role and organization records keyed by kind, tenant and ID. Provisioning is atomic; identities and roles are tenant-local. Roles are additive, and built-in admin-only management privileges cannot be delegated through custom roles. Organization hierarchy rejects cycles and foreign parent IDs. Organization metadata is not an authorization boundary. See README for limitations and setup.

## ADR-007: v0.4 organization-aware authorization
CRM application owns CustomerAccess outbound port. IdentityCustomerAccess bridges it to IAM application; the pure IAM domain policy evaluates subject membership, role permission/scope and resource organization. CRM service filters reads and guards creation before calling its repository. Tenant context comes from the authenticated session. Other modules are not yet organization-scoped. The organization hierarchy is security-sensitive and only built-in administrators may modify it.

## Shared authorization v0.5
CRM application -> AuthorizationPort -> IdentityAuthorization -> IdentityService -> domain policy. A request-local AccessFilter carries tenant, action, permission presence and authorized organizations. Repository applies bound SQL predicates before returning rows. Empty allowlist returns no records; an empty organization string is a distinct grant. IAM remains source of attributes. Authorization and persistence are synchronous and not atomic across multiple processes.

## Advanced authorization v0.6

IdentityStore persists Grant and Relationship domain records. IdentityService resolves active grants per action and produces an AccessFilter with organization allows, related resource IDs, and explicit deny sets. Legacy role grants remain additive. The filter enforces tenant isolation, deny precedence and valid resource organizations for related IDs. CRM repositories select by tenant and organization or tenant and record ID, then enforce the same filter before returning results. Use cases recheck each record. Time is evaluated once per filter using UTC Unix seconds; each HTTP request recomputes policy. Administrative writes are protected by the existing admin role. This is direct relationship authorization, not a general graph engine. Existing sessions are not snapshots of grants. SQL filtering is partial for relationship denies; no multi-process transactional authorization guarantees.

## Audit v0.7

`neko.audit.domain.model` defines AuditEvent; `application.ports` defines AuditStore; `application.service` provides the recording and bounded listing use cases; `adapters.sqlite` implements persistent storage; `adapters.http` wraps explicitly registered API routes and enforces tenant-specific audit reads. The composition root supplies the service. HTTP results are observations of the API, not the detailed reason for each authorization decision. Future work: audit domain mutations within a shared transaction, resource-level decision events with redacted metadata, retention and external immutable storage, capacity controls and PostgreSQL migration.


## v0.8
See [Persistence Engine](persistence.md). The composition root selects SQLite or PostgreSQL repositories. Shared libpq adapter implements UnitOfWork; migrations and tenant bootstrap use it. RLS, pooling and atomic business/audit operations remain future work.
