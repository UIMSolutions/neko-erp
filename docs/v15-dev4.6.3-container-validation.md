# Dev4.6.3 – isolierte native Containerprüfung

Voraussetzungen: Python 3, Podman oder Docker, Internetzugang für den Imagebau und genügend Speicher. Kein Compose-Provider erforderlich.

```bash
NEKO_CONTAINER_ENGINE=podman python3 scripts/test-container-local.py
```

Das Skript liest keine `neko.env`, verwendet ein zufällig benanntes Netzwerk und Datenvolume, einen eigenen PostgreSQL-17-Container ohne Host-Port und ein frisch gebautes ERP-Image. Der HTTP-Port wird vom Container-Engine vergeben und nur an Loopback gebunden. Testpasswörter werden zufällig erzeugt. Die normale ERP-Installation bleibt unangetastet. Nur erfolgreich angelegte Ressourcen dieses Testlaufs werden im finally-Block entfernt. Bei hartem Prozessabbruch können temporäre Ressourcen zurückbleiben; ihr Präfix wird am Anfang ausgegeben.

Geprüft werden HTTP-Sicherheitsheader, Lagerbestand, Wareneingang, Reservierung, Überreservierung, Stornierung und Warenausgang sowie der abschließende Journalabgleich. Outbox-Dispatch erfolgt bewusst manuell über die Test-API. Nicht abgedeckt: vollständige native CI, eingeschränkter DB-Runtime-Benutzer, Recovery und Restore-Drill. Das Schema bleibt 044. Keine Produktionsfreigabe.
