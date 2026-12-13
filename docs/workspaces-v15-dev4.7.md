# Arbeitsbereiche und Hilfe – v1.5 Dev4.7

Fachliche Navigation nach dem Vorbild rollenorientierter Fiori Spaces/Pages, nicht als SAP-Kopie. Die Zuordnung ist ausschließlich Präsentationslogik; Modulregistrierung, Berechtigungen, API und Datenbank bleiben unverändert. Neue sichtbare Beiträge ohne Zuordnung erscheinen unter Weitere Funktionen. Die Kategorien sind unabhängig aufklappbar, die Kategorie des neu geöffneten Arbeitsbereichs öffnet sich automatisch. Zustand gilt für die aktuelle Sitzung. Die Hilfe ist lokal durchsuchbar und zeigt ausschließlich sichtbare Arbeitsbereiche. Kontextlinks nutzen denselben Sichtbarkeitsfilter. Deutsch und Englisch bleiben unterstützt.

## Fachliche Leitlinien
- Stammdaten: gemeinsamer Geschäftspartner und Artikelstamm; fachliche Rollen statt doppelter Stammdaten.
- Order-to-Cash: Angebot, Auftrag, Lieferung, später Fakturierung und Zahlung.
- Procure-to-Pay: Bedarf, Anfrage, Angebot, Bestellung, Wareneingang, später Rechnungsprüfung und Zahlung.
- Lager: Bestandsjournal, Reservierung, nachvollziehbare Warenbewegung.
- Künftig: rollenbezogene Startseiten, Belegfluss, Aufgaben und Ausnahmen, eingebettete Analysen; keine leeren Menüs für nicht implementierte Funktionen.
- Clean Core: D/vibe.d, PostgreSQL, Ports/Adapter, transaktionale Outbox und klare Modulgrenzen bleiben erhalten. Keine ABAP-, SAP-Lizenz- oder HANA-Abhängigkeit.

Referenz: SAP Help Portal, Spaces and Pages / Launchpad-Bereiche und -Seiten verwalten, https://help.sap.com/docs/SAP_S4HANA_CLOUD/4fc8d03390c342da8a60f8ee387bca1a/e55f5cc8ccec490f83a00284659bce9f.html

Keine Datenbankmigration. Webressourcen und Beitragstexte werden beim Container-Neubau übernommen. Bestehende Datenbank sichern und `neko.env` beibehalten. Native Browser- und Containerprüfung dieser UI-Änderung stehen aus.
