# v1.5 Dev4.6 – Validierungskandidat

Basis: Dev4.5.2. Keine neue Migration; Schema 044 bleibt unverändert.

- Historischer PostgreSQL-Upgrade-Test: Migrationen 039–044, leere Reservierungs- und Versandtabellen nach Upgrade, Bestandsprüfung.
- Konsistenzprüfung: physischer Bestand, aktive Reservierungen, Reservierungsgrenzen, Zuordnung verbrauchter Reservierungen zu Warenausgangsbuchungen. Der Rückgabewert zählt verletzte Prüfregeln, nicht eindeutige Datensätze.
- Neue portable Regressionen für Reservierungsdrift, Mandantentrennung und Warenausgangsreferenzen.

## Lokale Prüfung

`bash scripts/validate-portable.sh` (Node.js, Python 3 mit SQLite >= 3.39).

Für die eigene Podman-Testinstallation kann die nur lesende Prüfung mit dem Datenbankeigentümer ausgeführt werden:

```sh
podman compose --env-file neko.env -f compose.yaml -f compose.app.yaml exec -T postgres psql -X -U neko -d neko -v ON_ERROR_STOP=1 -c 'SET row_security=off' -f - < scripts/inventory-consistency.sql
```

Erwartet: 0. Bei Abweichungen keine manuellen Korrekturen am Journal vornehmen.

## Freigabestatus

Gezielte Konsistenztests bestanden. Vollständiger portabler Lauf und native CI (D/vibe.d, PostgreSQL 17, Docker/Podman, Recovery, Backup/Restore) sind noch nicht bestätigt. Kein Produktionsrelease. Vor Aktualisierung Backup anlegen und vorhandene neko.env sowie Compose-Projektnamen beibehalten; keine Volumes löschen.
