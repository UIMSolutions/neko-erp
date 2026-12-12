# Dev2 RC11 — Docker linker fix
CI run 132131832378: native build and unit tests, SQLite and PostgreSQL HTTP integration reached completion. Docker release link failed: `/usr/bin/ld: cannot find -lz: No such file or directory`.
Add zlib1g-dev to build stage and explicitly install zlib1g in runtime stage. No API, schema or framework change. Static package declaration regression test added. Docker build and remaining CI gates require a new CI run; no production release claim.
