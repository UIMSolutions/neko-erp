# Dev4.8.1 – Benutzer- und Rollenpflege

Die Benutzer- und Rollenlisten bieten Suche, Sortierung und direkte Bearbeitung. Benutzer können aktiviert/deaktiviert, einer Organisation zugeordnet und mit Rollen versehen werden. Leere Passwörter bei bestehenden Benutzern erhalten den Hash; neue Benutzer brauchen ein Passwort. Der Server erzwingt weiterhin die Admin-Schutzregeln und validiert Rollen und Organisationen. Die Systemrolle admin ist nicht editierbar. Rollen zeigen direkte Benutzerzuweisungen, sofern Benutzerleserechte vorliegen; zusätzliche Grants werden weiterhin separat verwaltet.

Die Oberfläche bestätigt Rechteänderungen und liest den aktuellen Datensatz vor dem Speichern erneut. Das ist keine atomare Versionskontrolle. Passwortänderungen sind anhand öffentlicher Benutzerattribute nicht erkennbar. Kein physisches Löschen und keine neue API oder Migration. Bei Änderung des eigenen Benutzers muss die Anmeldung erneuert werden. Die IAM-Objektpflege verwendet weiterhin die bestehenden Backend-Berechtigungen.

Native Integration und Browserprüfung stehen aus. Schema 044 bleibt unverändert.
