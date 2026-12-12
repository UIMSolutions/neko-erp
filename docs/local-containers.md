# Local development with Podman or Docker

For Linux rootless Podman, enable the API with `systemctl --user enable --now podman.socket`. Install a Compose provider. Copy `.env.example` to `neko.env` with permissions 600 and replace both placeholders (including the database password in the DSN). Use random URL-safe passwords, at least 12 bytes for the ERP admin. Do not commit the file. Existing shell variables can override Compose env-file values; unset conflicting variables first.

Run `NEKO_CONTAINER_ENGINE=podman ./scripts/start-local.sh` (or `docker`). Default host ports are 5433 for PostgreSQL and 8080 for HTTP, loopback only. The internal PostgreSQL port remains 5432. Set `NEKO_POSTGRES_PORT` and `NEKO_HTTP_PORT` to change host ports. Existing deployments can retain their previous host port explicitly. The initial login is system/admin with the configured admin password; it is only bootstrapped on an empty identity store. Changing the environment does not reset a stored password. Never use `down -v` on a database with data to keep. Back up before upgrades. Existing databases do not change their database password on changing the container initialization variable either.

This setup is for development only; native Podman/Docker integration and password-reset tooling remain release gates. The user-confirmed Dev4.4 login is not a validation of these new changes.
