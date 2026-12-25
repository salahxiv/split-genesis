# Datenschutz

Stand: 25.12.2026. English version below.

> **Vor der Veröffentlichung zu ergänzen:** Name und Anschrift der verantwortlichen Person oder Firma, eine Kontaktadresse, der Standort des Servers und die Aufbewahrungsdauer von Protokollen und Sicherungen. Bis dahin ist dieser Text ein Entwurf und keine rechtlich geprüfte Datenschutzerklärung.

**Kurz:** kein Konto, keine Werbung, kein Tracking. Eine Gruppe bleibt auf deinem Gerät, bis du jemanden einlädst oder die Sicherung einschaltest.

## Auf deinem Gerät

Gruppen, Personen, Ausgaben, Zahlungen und Einstellungen liegen in einer Datenbank auf dem Gerät. Deine IBAN und der Zugang zum Server liegen im geschützten Speicher des Betriebssystems. Die IBAN verlässt das Gerät nur in dem GiroCode, den du selbst zeigst.

Die Kamera wird nur zum Scannen von Einladungen benutzt, Bilder werden nicht gespeichert.

## In geteilten Gruppen

Sobald du jemanden einlädst, einer Gruppe beitrittst oder die Sicherung einschaltest, überträgt die App an den Server:

| Daten | Wozu |
|---|---|
| Gruppenname, Namen der Personen, Ausgaben, Zahlungen, Wiederholungen, Notizen | damit alle in der Gruppe denselben Stand sehen |
| frühere Fassungen und gelöschte Einträge samt Zeitpunkt und Gerät | für den Verlauf und zum Zurückholen |
| eine zufällige Kennung ohne Namen und E-Mail-Adresse | statt eines Kontos |
| IP-Adresse und Kennung der App je Anmeldung | speichert der Anmeldedienst (Supabase Auth) zum Schutz vor Missbrauch |

Lesen können die Einträge alle Personen mit Zugriff auf die Gruppe und wer den Server betreibt. Sie sind auf dem Weg verschlüsselt (HTTPS), auf dem Server aber nicht Ende zu Ende.

Bitte trage bei anderen Personen nur ein, was für die Abrechnung nötig ist. Ein Spitzname genügt.

## Wechselkurse

Für Ausgaben in anderer Währung fragt die App `api.frankfurter.dev` nach den Kursen eines Tages. Übertragen werden das Datum und, wie bei jeder Verbindung, deine IP-Adresse. Keine Beträge, keine Namen.

## Löschen

- **Eine Ausgabe löschen:** Sie verschwindet aus der Rechnung und bleibt im Verlauf, damit sie sich zurückholen lässt.
- **Gruppe verlassen:** Dein Gerät verliert den Zugriff. Deine Einträge bleiben für die anderen erhalten. Verlässt die letzte Person eine Gruppe, wird die Gruppe samt Verlauf auf dem Server gelöscht.
- **Alle Daten auf dem Server löschen** (Einstellungen): entfernt deine Kennung, deine Anmeldungen und alle Gruppen, die niemand sonst benutzt. In geteilten Gruppen bleiben die Einträge ohne Bezug zu deiner Kennung stehen.
- **App löschen:** entfernt die Daten auf dem Gerät, nicht die auf dem Server.

## Deine Rechte

Du kannst Auskunft, Berichtigung, Löschung, Einschränkung und Herausgabe deiner Daten verlangen, der Verarbeitung widersprechen und dich bei einer Datenschutzbehörde beschweren. Ausgaben lassen sich in der App als CSV und PDF ausgeben.

---

# Privacy

As of 25 December 2026.

> **To be added before publication:** name and address of the person or company responsible, a contact address, the location of the server, and how long logs and backups are kept. Until then this text is a draft and has not been checked by a lawyer.

**In short:** no account, no ads, no tracking. A group stays on your device until you invite somebody or switch on the backup.

## On your device

Groups, people, expenses, payments and settings are kept in a database on the device. Your IBAN and the access to the server are kept in the protected storage of the operating system. The IBAN only leaves the device in a GiroCode you show yourself.

The camera is only used to scan invitations. No pictures are stored.

## In shared groups

As soon as you invite somebody, join a group or switch on the backup, the app sends to the server:

| Data | Purpose |
|---|---|
| Name of the group, names of the people, expenses, payments, recurring expenses, notes | so that everybody in the group sees the same |
| earlier versions and deleted entries with time and device | for the history and for bringing them back |
| a random identifier without name or email address | instead of an account |
| IP address and identifier of the app for each sign-in | stored by the sign-in service (Supabase Auth) to prevent abuse |

The entries can be read by everybody with access to the group and by whoever runs the server. They are encrypted on the way (HTTPS), but not end to end.

Please enter only what is needed for the calculation about other people. A nickname is enough.

## Exchange rates

For expenses in another currency the app asks `api.frankfurter.dev` for the rates of a day. It sends the date and, as with every connection, your IP address. No amounts, no names.

## Deleting

- **Delete an expense:** it no longer counts and stays in the history so that it can be brought back.
- **Leave a group:** your device loses access. Your entries stay for the others. When the last person leaves, the group and its history are deleted from the server.
- **Delete all data on the server** (settings): removes your identifier, your sign-ins and all groups nobody else uses. In shared groups the entries stay, without a link to your identifier.
- **Delete the app:** removes the data on the device, not the data on the server.

## Your rights

You can ask for access, correction, deletion, restriction and a copy of your data, object to the processing, and complain to a data protection authority. Expenses can be exported in the app as CSV and PDF.
