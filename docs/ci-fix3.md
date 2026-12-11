# RC2 CI Fix 3

GitHub run log archive logs_131725298932.zip: `dub test --compiler=ldc2` failed because IAM used the reserved D keyword `scope` as an identifier. Renamed it to `accessScope` in seven IAM source files (23 occurrences). JSON keys `scope`, scope values and scope(exit) guards are unchanged. No schema or dependency changes.

Portable suite passed locally. Native compilation remains pending on GitHub.
