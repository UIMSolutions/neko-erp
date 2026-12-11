# Dev2 RC4 — CI healthcheck fix

GitHub Actions run log `logs_132034795051.zip`, 2026-12-11 17:49 UTC: postgres:17 pulled successfully; Docker create exited 125 with `unknown shorthand flag: 'U' in -U`. The runner's command-line parser does not treat single quotes as shell quoting. Use double quotes around the health command in the folded YAML service options. No database or business logic changes; schema 040 and exact vibe.d 0.10.7 remain unchanged.

The portable regression checks tokenization under a double-quote-only parser (a model, not the actual GitHub runner). Run `bash scripts/validate-portable.sh`. Push the updated workflow and start Kernel validation again; the actual container initialization, build and native tests are not yet verified. Do not release until all native gates pass.
