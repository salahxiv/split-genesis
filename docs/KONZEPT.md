# Split Genesis: Konzept

Stand: 25.12.2026. Dieses Dokument beschreibt, was die App sein soll und warum. Klickbare Entwürfe: [`entwuerfe.html`](entwuerfe.html) (im Browser öffnen).

## 1. Kurzfassung

Split Genesis teilt gemeinsame Kosten. Die App gewinnt nicht über die Zahl der Funktionen, sondern darüber, dass man ihr die Zahlen glaubt.

| Versprechen | Was das konkret heißt |
|---|---|
| **Die Rechnung geht auf** | Beträge sind ganze Cent, die Summe aller Salden ist immer null, jeder Saldo lässt sich mit „Warum?“ bis zur einzelnen Ausgabe aufklappen |
| **Nichts verschwindet** | Eintragen geht ohne Netz. Was noch nicht übertragen ist, sieht man. Gelöschtes und Überschriebenes lässt sich zurückholen |
| **Keine Hürde** | Kein Konto, keine Tagesgrenze, keine Wartezeit. Beitritt per Link, Code oder QR |

**Zielgruppe:** zuerst Reisegruppen und Freunde, dann WGs und Paare. In allen untersuchten Produkten loben Nutzer den Einsatz auf Reisen deutlich öfter als im Haushalt.

## 2. Was der Markt zeigt

Grundlage: 8.311 Bewertungen aus App Store und Google Play (01.01.2025 bis 23.12.2026), 138 Issues von Spliit und die Herstellerangaben von acht Produkten. 650 negative Bewertungen wurden von Hand kodiert.

| Beobachtung | Folge für uns |
|---|---|
| Splitwise: 166 von 250 negativen Bewertungen nennen Limit, Abo oder Wartezeit | Eintragen wird nie begrenzt |
| Tricount: 120 von 261 melden falsche Salden, Sync-Probleme oder verschwundene Gruppen | Verlässlichkeit ist das Hauptthema, nicht eine Zusatzfunktion |
| Tricount hat den Export gestrichen, 65 Nutzer vermissen ihn | CSV und PDF gehören in die kostenlose App |
| Splid ist beliebt (61 von 3.800 Bewertungen mit 1 bis 3 Sternen); gewünscht werden Datum, Suche, Belegfoto, Sicherung, Pfand | Splid ist der Maßstab für Einfachheit; diese Lücken schließen wir |
| Spliit: 19 von 138 Issues betreffen Rundung und Aufteilung, dazu scheitert die deutsche Kommaeingabe | Beides sind Pflichttests |
| Cashinator bietet „ohne Konto, ohne Werbung, ohne Abo, offline“ | Das allein ist kein Alleinstellungsmerkmal |
| Nur 20 von 8.311 Bewertungen erwähnen „offline“ | Offline ist Voraussetzung, aber kein Werbespruch |

**Mögliche Lücken** (bei keinem der acht Produkte dokumentiert, das ist kein Beweis): was bei gleichzeitigen Änderungen ohne Netz passiert, und ein GiroCode zum Begleichen.

**Grenzen der Analyse:** Bewertungen sind selbst gewählt und nicht repräsentativ, Reddit fehlt, keine App wurde installiert. Zahlungsbereitschaft ist nicht belegt.

## 3. Hauptabläufe

| Ablauf | Heute | Ziel |
|---|---|---|
| Gleich geteilte Ausgabe, ab App-Start | 8 Eingaben | 4: Gruppe, „Ausgabe eintragen“, Betrag, Speichern |
| Ausgabe bearbeiten | andere Maske als beim Anlegen, verliert Angaben | dieselbe Maske, verliert nichts |
| Beitreten | funktioniert online nicht | Code oder QR, Vorschau, „Wer bist du?“ |
| Verstehen, warum man etwas schuldet | nicht möglich | ein Tipp auf die Person |
| Gerätewechsel | Cloud-Zugriff verloren | Wiederherstellungscode |

## 4. Gestaltung

Die Bildsprache kommt aus dem, was auf dem Tisch liegt, wenn man abrechnet: Kassenbon, Kugelschreiber, Textmarker.

- **Die Saldenwaage** ist das Erkennungszeichen. Jede Person steht an einer Mittellinie: rechts, wer Geld bekommt, links, wer noch zahlt. Man sieht, dass beide Seiten gleich lang sind.
- **Der Bon** erklärt einen Saldo Zeile für Zeile, unten steht die Summe.
- **Farben:** Kugelschreiberblau für alles, was man antippen kann. Petrol für „bekommt“, Himbeere für „zahlt“. Beides unterscheidet sich auch bei Rot-Grün-Schwäche, und nie steht eine Farbe allein: Es gibt immer Wort, Seite oder Vorzeichen. Textmarkergelb nur, wenn jemand etwas entscheiden muss.
- **Schrift:** die Systemschrift mit gleich breiten Ziffern. So funktionieren große Textgrößen und Namen in jeder Schrift.
- **Die Ausgabe ist ein Satz:** „Anna hat bezahlt, gleich für alle.“ Jedes hervorgehobene Wort lässt sich antippen. Der Normalfall braucht keinen Tipp.
- **Sprache:** „bekommt“ und „zahlt noch“ statt Soll, Haben, Plus und Minus.

## 5. Rechenregeln

- Beträge sind Ganzzahlen in der kleinsten Einheit der Währung (Euro 2 Nachkommastellen, Yen 0, Kuwait-Dinar 3). Gerechnet wird nie mit Fließkommazahlen.
- **Restcent:** Beim Teilen bekommt den übrigen Cent, wer den größten Rest hat. Bei Gleichstand entscheidet ein fester Wert aus Ausgabe und Person. Jedes Gerät kommt zum selben Ergebnis, und über viele Ausgaben trifft es nicht immer dieselbe Person.
- **Fremdwährung:** Der Kurs vom Tag der Ausgabe wird mit ihr gespeichert und ändert sich danach nicht. Er lässt sich überschreiben, etwa mit dem Kurs der Kreditkarte. Umgerechnet wird der Gesamtbetrag, danach wird verteilt. Fehlt ein Kurs, fragt die App und rechnet die Ausgabe so lange nicht ein. Sie rät nie.
- **Gruppenwährung:** änderbar, solange es keine Ausgaben gibt.
- **Vereinfachte Zahlungen** ändern nie einen Saldo, nur wer an wen zahlt. Es sind höchstens „Zahl der Personen minus eins“.
- **Pfand und Gutschriften** sind Ausgaben mit umgekehrter Richtung.

## 6. Daten und Abgleich

- Jede Sache (Gruppe, Mitglied, Ausgabe, Zahlung, Wiederholung) ist **ein Eintrag**, der als Ganzes gespeichert, versioniert und übertragen wird. Eine Ausgabe kann deshalb nie ohne ihre Aufteilung ankommen.
- Die App liest nur die Datenbank auf dem Gerät. Der Abgleich läuft im Hintergrund.
- Eine Gruppe bleibt **nur auf dem Gerät**, bis jemand einlädt oder die Sicherung einschaltet. Erst dann entsteht eine anonyme Kennung auf dem Server.
- Mitglieder werden nie gelöscht, nur als entfernt markiert. Ihre Ausgaben bleiben.

| Zwei Geräte ändern gleichzeitig | Ergebnis |
|---|---|
| verschiedene Angaben, etwa Titel und Datum | beides wird übernommen |
| dieselbe Angabe oder beide den Betrag oder die Aufteilung | die zuerst übertragene Fassung gilt, die eigene bleibt sichtbar und lässt sich mit einem Tipp übernehmen |
| eines löscht, eines bearbeitet | gelöscht, die Bearbeitung lässt sich zurückholen |
| zwei ähnliche Ausgaben | beide bleiben |

**Elf Szenarien** sind Pflichttests: beide ändern dieselbe Ausgabe ohne Netz; beide legen ähnliche Ausgaben an; Löschen gegen Bearbeiten; beide löschen; Anlegen, während das andere Gerät offline ist; Verbindungsabbruch nach dem Senden; Serverfehler; dieselbe Änderung mehrfach übertragen; Änderungen in anderer Reihenfolge; App-Ende mitten im Abgleich; lange Offline-Zeit.

Betrag, Währung, Kurs, Zahler und Aufteilung zählen dabei als eine Angabe. Eine Mischung aus zwei Fassungen kann es nicht geben.

**Einladung:** ein zufälliger Code mit 12 Zeichen, als Link, QR und zum Abtippen. Er läuft ab, lässt sich widerrufen, und die Vorschau zeigt nur Gruppenname und Zahl der Personen.

**Update von alten Versionen:** Die neue App liest die alte Datenbank und legt eine neue an. Die alte Datei wird nicht verändert und bleibt als Sicherung liegen.

## 7. Bewertung der bestehenden Teile

| Teil | Urteil | Grund |
|---|---|---|
| Riverpod, SQLite, Supabase, Projektstruktur | behalten | passend, Vorgabe |
| Greedy-Verfahren für Ausgleichszahlungen | behalten | richtig, jetzt auf ganzen Cent |
| Kategorien, Gruppenarten, Onboarding-Idee, Hell und Dunkel | verbessern | übersetzen, kürzen |
| CSV- und PDF-Export | umbauen | auf neue Daten und Formate |
| Geldrechnung, Umrechnung, Eingabe | ersetzen | Restcents, feste Ersatzkurse, Komma |
| Lokale Datenbank, Repositories, Abgleich, Einladung, Serverregeln | ersetzen | Datenverlust und falsche Zustände möglich |
| Anlegen- und Bearbeiten-Maske, Gruppenansicht, Mitgliederansicht | ersetzen | zwei Masken mit verschiedenem Verhalten, 1.900 Zeilen in einer Datei |
| Benachrichtigungen über einen öffentlichen Dienst | entfernen | passt nicht zum Datenschutz |
| „Freunde“-Tab, Kommentar- und Beleg-Platzhalter | entfernen | ohne Funktion |

## 8. Umfang

**In dieser Fassung:** alles aus den Abschnitten 3 bis 6, dazu Suche und „nur meine“, Verlauf mit Zurückholen, wiederkehrende Ausgaben, Pfand und Gutschrift, CSV und PDF, GiroCode mit „IBAN kopieren“, Statistik, Deutsch und Englisch.

**Vor der ersten Veröffentlichung:** Einladungen als Web-Adresse. Den heutigen Link `splitgenesis://` machen viele Messenger nicht antippbar, Code und QR gehen immer. Nötig sind eine Domain und eine kleine Seite, die auch erklärt, was zu tun ist, wenn die App fehlt.

**Später, nach Rückmeldungen echter Nutzer:** Belegfotos, Import aus Splitwise und Tricount, Widgets, Browser-Ansicht für Leute ohne App.

**Bewusst nicht:** Bankanbindung, Chat, Freundesliste, Texterkennung über bezahlte Dienste, automatische Mahnungen an andere.

## 9. Wachstum und Geld

- **Verbreitung:** Jede Gruppe lädt im Schnitt mehrere Leute ein, die Einladung ist also der wichtigste Bildschirm. Sie muss ohne Konto in unter einer Minute funktionieren.
- **Pro-Version, nur als Vorschlag:** Einmalkauf statt Abo, weil die Nutzung selten und reisebezogen ist. Vergleichbare Einmalkäufe liegen bei 1,99 bis 17,99 €. Geeignet wären Zusätze wie Belegfotos mit Speicherplatz oder Farbthemen. Nichts, was heute kostenlos ist, wird eingeschränkt.
- **Vor einer Entscheidung zu klären:** Zahlungsbereitschaft, über einen Preistest oder Gespräche.

## 10. Woran wir Erfolg messen

| Größe | Ziel |
|---|---|
| Salden, deren Summe nicht null ist | 0, in Zufallstests und auf zwei Geräten |
| Verlorene Änderungen in den elf Szenarien aus Abschnitt 6 | 0 |
| Eingaben für eine gleich geteilte Ausgabe | 4 ab App-Start |
| Gruppe mit 1.000 Ausgaben öffnen | unter 300 ms |
