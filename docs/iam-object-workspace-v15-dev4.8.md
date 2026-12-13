# Dev4.8 — Mandanten- und Organisationspflege

Die bisherige generische Eingabemaske wird durch eine durchsuchbare, nach Namen sortierte Liste und einen expliziten Anlege-/Bearbeitungsmodus ersetzt. Die bestehenden IAM-HTTP-Adapter und Anwendungsdienste bleiben unverändert. Nur Benutzer mit der jeweiligen Manage-Berechtigung erhalten Aktionen; die serverseitige Autorisierung bleibt maßgeblich.

- IDs bestehender Objekte sind nicht editierbar. Der Systemmandant bleibt aktiv. Bei einer Mandantenanlage ist ein initiales Administratorpasswort erforderlich; bei Änderungen wird kein Passwort abgefragt.
- Organisationen können umbenannt, aktiviert/deaktiviert und einer anderen übergeordneten Organisation zugeordnet werden. Die Auswahl schließt das Objekt und seine Nachkommen aus; der Backend-Dienst prüft die Hierarchie erneut. Änderungen der Hierarchie und Deaktivierungen erfordern Bestätigung.
- Vor dem Speichern wird der Datensatz nochmals gelesen. Abweichungen werden als Konflikt behandelt. Diese Prüfung ist **keine atomare Versionskontrolle**; gleichzeitige Änderungen zwischen Lesen und Schreiben sind weiterhin möglich. Der vorhandene Organisations-Endpunkt ist ein Upsert.
- Änderungen am eigenen Mandanten invalidieren die Sitzung; erneute Anmeldung ist erforderlich.
- Keine physische Löschung, kein neuer API-Endpunkt, keine Schemaänderung. Verwendungsnachweis, transaktionale Versionsprüfung und kontrollierte Löschung bleiben offen.
- Die kontextbezogene Hilfe ist in Deutsch und Englisch ergänzt.

Validierung: `node tests/iam_object_workspace.js`, `node --check web/app.js`, `bash scripts/validate-portable.sh`. Die gezielten JS-Tests prüfen die Hilfsfunktionen, nicht den vollständigen Browserablauf.
