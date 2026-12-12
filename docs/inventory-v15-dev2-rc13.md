# Dev2 RC13 – Container runtime

CI run 132331710952 passed backup and restore, then failed readiness with curl exit 7. Container logs were not captured, so the exact cause remains unknown. Explicitly install the Ubuntu 24.04 LDC shared runtime package observed in the build stage, check linked libraries in the final image, and capture container state/logs before cleanup. This is a preventive dependency fix, not a confirmed root cause. No business logic or schema change. Native Docker validation pending.
