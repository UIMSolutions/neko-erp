# RC3 module contributions

`web/modules.json` is a trusted build-time manifest embedded into the executable. It registers modules in dependency order and declares bilingual navigation and help contributions. Existing screen handlers remain static. New screens require D/JS implementation and a rebuild. The IAM permission catalog remains static; manifest permissions are references, not grants.

GET `/api/v1/contributions` returns only contributions visible to the authenticated session based on module activation and IAM permissions. GET `/api/v1/search?q=...&lang=de` searches visible navigation/help and uses the existing protected CRM list use case for customer search. Results are bounded, but CRM search still scans authorized records in memory; no index or generic search provider yet. Search results navigate to screens rather than individual records. Help is a bilingual catalog, not full context-sensitive documentation.

No new migration. Notifications remain temporary; persistent notifications, automatic permission registration, generic providers, and dynamic loading are deferred. The existing security limitations and release gates still apply.

DUB pins vibe-d to exactly 0.10.7, without fallback. Public availability of this version could not be confirmed during authoring. `dub build` must resolve that exact version; if unavailable, supply a verified matching package via DUB's supported local package mechanism or wait for availability. Do not silently substitute another release. No compiler, DUB, PostgreSQL or Docker execution was available. CI is supplied but has not run. Verify `dub test`, `dub build`, and `scripts/integration.sh` on disposable databases before use.
