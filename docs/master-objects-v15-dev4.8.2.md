# Dev4.8.2 – Geschäftspartner und Artikel

Die Arbeitsbereiche CRM und PIM nutzen eine gemeinsame Listen- und Bearbeitungsansicht. Suche nach Nummer, Name, ID und Organisation, Statusfilter, alphabetische Sortierung, direkte Aktionen, Speichern und Abbrechen. Die Rechte für Lesen, Anlegen und Ändern bleiben getrennt; die API prüft weiterhin den konkreten Ressourcenbereich. Bei Anlage werden ausschließlich die von der API gelieferten Organisationen angeboten.

Bestehende Nummern, IDs und Organisationszuordnungen sind unveränderlich; bei Artikeln gilt dies auch für die Mengeneinheit. Updates übermitteln die gelesene Version an die vorhandene serverseitige Konfliktprüfung. Statuswechsel entsprechen den Domain-Regeln: aktiv ↔ inaktiv ↔ archiviert. Archivierte Datensätze können zunächst inaktiv gesetzt werden, ohne andere Stammdaten zu ändern. Statuswechsel benötigen Bestätigung. Keine physische Löschung und kein automatischer Verwendungsnachweis in diesem Schritt. Vor Statuswechsel offene Belege und Lagerbestände prüfen.

Kontexthilfe auf Deutsch und Englisch. Keine Änderung der API, des D-Codes oder des Schemas 044. Die UI ist eine Weiterentwicklung in Richtung Fiori-Object-Page, keine vollständige Implementierung eines SAP-Objektmodells.

Validierung: JavaScript-Syntax, alle vorhandenen JavaScript-Tests, neuer Master-Object-Test und Manifestprüfung lokal bestanden. Native Integration und Browserinteraktion nicht ausgeführt.
