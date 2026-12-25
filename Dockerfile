FROM ubuntu:24.04 AS build
RUN apt-get update && apt-get install -y --no-install-recommends ldc dub libssl-dev libsqlite3-dev libsodium-dev libpq-dev zlib1g-dev ca-certificates gcc && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY dub.json dub.selections.json ./
COPY source ./source
COPY web ./web
RUN dub build --compiler=ldc2 --build=release
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends libssl3t64 libsqlite3-0 libsodium23 libpq5 zlib1g libphobos2-ldc-shared106 ca-certificates curl && rm -rf /var/lib/apt/lists/* && useradd --system --uid 10001 --create-home neko && mkdir -p /data/files && chown -R neko:neko /data
WORKDIR /app
COPY --from=build /src/neko-erp /app/neko-erp
COPY migrations /app/migrations
RUN ldd /app/neko-erp > /tmp/neko-ldd.txt && cat /tmp/neko-ldd.txt && ! grep -q "not found" /tmp/neko-ldd.txt
USER neko
ENV NEKO_BIND=0.0.0.0 NEKO_DB=/data/neko.sqlite3 NEKO_FILES_ROOT=/data/files
EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s CMD curl -fsS http://127.0.0.1:8080/ready || exit 1
ENTRYPOINT ["/app/neko-erp"]
