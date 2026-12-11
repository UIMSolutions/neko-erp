# Dev2 RC9 — compiler corrections

CI evidence: logs_132118825031.zip, dub test --compiler=ldc2.
- CRM memory unit test: construct replacement Customer instead of assigning read-only name.
- IAM: iterate std.json.JSONValue.array explicitly; native unit tests cover valid and invalid arrays.
- Platform: alias the project ModuleInfo to avoid conflict with the D runtime symbol.
- Portable static regression added. No changes to SQL schema 040, REST contracts or vibe-d 0.10.7.
Native compilation and integration remain pending; portable checks do not certify them.
