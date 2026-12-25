// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get about => 'Über die App';

  @override
  String get accountDeleted =>
      'Auf dem Server gelöscht. Deine Gruppen sind weiter auf diesem Gerät.';

  @override
  String get addExpense => 'Ausgabe eintragen';

  @override
  String get addLaterHint =>
      'Du kannst Leute auch später ergänzen oder per Einladung selbst beitreten lassen.';

  @override
  String get addPerson => 'Person hinzufügen';

  @override
  String get allSettled => 'Alles ausgeglichen';

  @override
  String get amount => 'Betrag';

  @override
  String get appearance => 'Darstellung';

  @override
  String get backedUp => 'Die Gruppe ist jetzt gesichert.';

  @override
  String get balances => 'Salden';

  @override
  String get bringBack => 'Wieder in die Gruppe aufnehmen';

  @override
  String get byAmounts => 'nach Beträgen';

  @override
  String get byCategory => 'Nach Kategorie';

  @override
  String get byMonth => 'Nach Monat';

  @override
  String get byPercent => 'nach Prozent';

  @override
  String get byPerson => 'Nach Person';

  @override
  String get byShares => 'nach Anteilen';

  @override
  String get cameraDenied =>
      'Die App darf die Kamera nicht benutzen. Erlaube es in den Einstellungen des Telefons oder tippe den Code ein.';

  @override
  String get cameraProblem =>
      'Die Kamera lässt sich gerade nicht benutzen. Du kannst den Code auch eintippen.';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get catAccommodation => 'Unterkunft';

  @override
  String get catDrinks => 'Getränke';

  @override
  String get category => 'Kategorie';

  @override
  String get catEntertainment => 'Freizeit';

  @override
  String get catFood => 'Essen';

  @override
  String get catGeneral => 'Allgemein';

  @override
  String get catGifts => 'Geschenke';

  @override
  String get catGroceries => 'Einkauf';

  @override
  String get catHealth => 'Gesundheit';

  @override
  String get catShopping => 'Shopping';

  @override
  String get catSports => 'Sport';

  @override
  String get catSubscriptions => 'Abos';

  @override
  String get catTransport => 'Fahrten';

  @override
  String get catTravel => 'Reise';

  @override
  String get catUtilities => 'Miete und Nebenkosten';

  @override
  String get choose => 'Auswählen';

  @override
  String get close => 'Schließen';

  @override
  String get closeSearch => 'Suche schließen';

  @override
  String get code => 'Code';

  @override
  String get codeExpired =>
      'Diese Einladung ist abgelaufen. Lass dir eine neue schicken.';

  @override
  String get codeInvalid =>
      'Diesen Code gibt es nicht. Prüfe ihn auf Tippfehler.';

  @override
  String get codeRevoked =>
      'Diese Einladung wurde zurückgezogen. Lass dir eine neue schicken.';

  @override
  String get codeThrottled =>
      'Zu viele Versuche. Probier es in 15 Minuten noch einmal.';

  @override
  String get codeUsedUp =>
      'Diese Einladung wurde schon zu oft benutzt. Lass dir eine neue schicken.';

  @override
  String conflictChanged(String who, String what) {
    return '$who hat $what gleichzeitig geändert. Diese Fassung gilt jetzt.';
  }

  @override
  String conflictDeleted(String who, String what) {
    return '$who hat $what gelöscht, während du etwas geändert hast.';
  }

  @override
  String get continueAsCopy => 'Als eigene Kopie weiterführen';

  @override
  String converted(String amount, String rate) {
    return 'etwa $amount, $rate';
  }

  @override
  String get copied => 'Kopiert';

  @override
  String get copiesBody =>
      'Alle geteilten Gruppen laufen als Kopien weiter, die es nur auf diesem Telefon gibt. Änderungen der anderen kommen hier nicht mehr an.';

  @override
  String get copy => 'Kopieren';

  @override
  String get copyIban => 'IBAN kopieren';

  @override
  String get createFirstGroup => 'Erste Gruppe anlegen';

  @override
  String get createGroup => 'Gruppe anlegen';

  @override
  String get createInvite => 'Einladung erstellen';

  @override
  String get createRecovery => 'Wiederherstellungscode erstellen';

  @override
  String get createRecoveryHint =>
      'Damit holst du deine geteilten Gruppen auf ein neues Telefon';

  @override
  String get csvHint => 'Für Tabellenprogramme, mit einer Spalte je Person';

  @override
  String get currency => 'Währung';

  @override
  String currencyButton(String code) {
    return 'Währung $code, ändern';
  }

  @override
  String currencyFixed(String code) {
    return '$code, seit der ersten Ausgabe fest';
  }

  @override
  String get date => 'Datum';

  @override
  String get decimalKey => 'Komma';

  @override
  String get defaultCurrency => 'Währung für neue Gruppen';

  @override
  String get delete => 'Löschen';

  @override
  String get deleteAccount => 'Meine Daten auf dem Server löschen';

  @override
  String get deleteAccountBody =>
      'Du verlässt alle geteilten Gruppen. Gruppen, in denen sonst niemand ist, werden auf dem Server gelöscht. In Gruppen mit anderen bleiben deine Einträge stehen, weil deren Salden davon abhängen. Auf diesem Gerät bleibt alles als eigene Kopie erhalten.';

  @override
  String get deleteAccountHint =>
      'Beendet deinen Zugriff auf alle geteilten Gruppen';

  @override
  String get deleted => 'Gelöscht';

  @override
  String get deleteDigit => 'Letzte Ziffer löschen';

  @override
  String get deleteForAll => 'Gruppe für alle löschen';

  @override
  String get deleteForAllHint =>
      'Die Gruppe wird auf dem Server gelöscht, und niemand kann sie mehr gemeinsam bearbeiten. Jedes Gerät behält seinen letzten Stand.';

  @override
  String get deleteGroup => 'Gruppe löschen';

  @override
  String get deleteHint =>
      'Die Gruppe gibt es nur auf diesem Gerät. Sie lässt sich nicht zurückholen. Exportiere sie vorher, falls du die Zahlen noch brauchst.';

  @override
  String get discard => 'Verwerfen';

  @override
  String get discardBody => 'Deine Eingaben sind noch nicht gespeichert.';

  @override
  String get discardTitle => 'Änderungen verwerfen?';

  @override
  String get done => 'Fertig';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get editExpense => 'Ausgabe bearbeiten';

  @override
  String get endAccess => 'Zugriff beenden?';

  @override
  String get endAccessHint =>
      'Alle Geräte dieser Person verlieren sofort den Zugriff, und offene Einladungen werden ungültig. Die Einträge bleiben.';

  @override
  String get endAccessInvited =>
      'Auch alle entfernen, die über Einladungen dieser Person dazukamen';

  @override
  String get endAccessOwn =>
      'Das ist ein anderes Gerät von dir. Es verliert sofort den Zugriff, und offene Einladungen werden ungültig.';

  @override
  String get enterRate => 'Kurs eingeben';

  @override
  String get entries => 'Alle Einträge';

  @override
  String get equalForAll => 'gleich für alle';

  @override
  String equalForSome(int count) {
    return 'gleich für $count Personen';
  }

  @override
  String everyMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'alle $count Monate',
      one: 'jeden Monat',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'alle $count Wochen',
      one: 'jede Woche',
    );
    return '$_temp0';
  }

  @override
  String everyYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'alle $count Jahre',
      one: 'jedes Jahr',
    );
    return '$_temp0';
  }

  @override
  String get exchangeRate => 'Wechselkurs';

  @override
  String get expense => 'Ausgabe';

  @override
  String get expenseGone =>
      'Diese Ausgabe wurde gelöscht. Du findest sie in den Gruppeneinstellungen unter „Gelöschte Einträge“.';

  @override
  String get exportHint => 'Alle Einträge als CSV oder PDF';

  @override
  String get exportTitle => 'Exportieren';

  @override
  String get fetchRates => 'Kurse holen';

  @override
  String get formerMember =>
      'Nicht mehr in der Gruppe, aber noch nicht ausgeglichen';

  @override
  String get formerSettled => 'Nicht mehr in der Gruppe';

  @override
  String get fromRepetition => 'Automatisch aus einer Wiederholung angelegt';

  @override
  String giroHint(String name) {
    return 'Lass $name den Code mit der Banking-App scannen. Empfänger, Betrag und Zweck sind dann ausgefüllt.';
  }

  @override
  String get giroNeedsIban =>
      'Für den QR-Code braucht die App deinen Namen und deine IBAN. Beides bleibt auf diesem Gerät.';

  @override
  String get gotMany => 'haben Geld zurückbekommen';

  @override
  String get gotOne => 'hat Geld zurückbekommen';

  @override
  String get gotYou => 'hast Geld zurückbekommen';

  @override
  String get groupCurrencyHint =>
      'In dieser Währung werden alle Salden gerechnet. Nach der ersten Ausgabe fest.';

  @override
  String get groupFull => 'Diese Gruppe ist voll.';

  @override
  String get groupGone => 'Diese Gruppe ist nicht mehr auf diesem Gerät.';

  @override
  String get groupName => 'Name der Gruppe';

  @override
  String get groupSettings => 'Gruppeneinstellungen';

  @override
  String get hasPaidTo => 'hat bezahlt an';

  @override
  String get haveInvite => 'Ich habe eine Einladung';

  @override
  String get havePaidTo => 'hast bezahlt an';

  @override
  String get history => 'Verlauf';

  @override
  String historyCreated(String who, String what) {
    return '$who hat $what angelegt';
  }

  @override
  String historyDeleted(String who, String what) {
    return '$who hat $what gelöscht';
  }

  @override
  String get historyEmpty => 'Noch nichts';

  @override
  String historyRestored(String who, String what) {
    return '$who hat $what zurückgeholt';
  }

  @override
  String historyUpdated(String who, String what) {
    return '$who hat $what geändert';
  }

  @override
  String get ibanHint =>
      'Für den QR-Code zum Überweisen. Bleibt auf diesem Gerät.';

  @override
  String get ibanInvalid =>
      'Das ist keine gültige IBAN. Prüfe sie auf Tippfehler.';

  @override
  String get ibanOutside =>
      'Der QR-Code geht nur mit einem Konto im Europäischen Wirtschaftsraum.';

  @override
  String get importFailed =>
      'Die Daten der alten App-Version konnten noch nicht übernommen werden. Sie sind weiter auf diesem Gerät gespeichert.';

  @override
  String incomplete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Bei $count Ausgaben fehlt, wer bezahlt hat oder mitmacht. Sie zählen noch nicht mit.',
      one:
          'Bei einer Ausgabe fehlt, wer bezahlt hat oder mitmacht. Sie zählt noch nicht mit.',
    );
    return '$_temp0';
  }

  @override
  String get invite => 'Einladen';

  @override
  String invitedBy(String name) {
    return 'eingeladen von $name';
  }

  @override
  String get inviteHint =>
      'Wer die Einladung hat, sieht und bearbeitet alles in dieser Gruppe.';

  @override
  String get inviteHintFirst =>
      'Bisher gibt es diese Gruppe nur auf diesem Gerät. Mit der ersten Einladung liegt sie auch auf dem Server, damit alle dasselbe sehen. Wer die Einladung hat, sieht und bearbeitet alles darin.';

  @override
  String inviteMessage(String group, String link, String code) {
    return 'Komm in die Gruppe „$group“ in Split Genesis: $link\n\nOder öffne die App, tippe auf „Beitreten“ und gib diesen Code ein: $code';
  }

  @override
  String get inviteReady => 'Die Einladung ist fertig';

  @override
  String get inviteScanHint =>
      'Lass die anderen den Code scannen oder schick ihn.';

  @override
  String inviteTitle(String group) {
    return 'Andere in „$group“ einladen';
  }

  @override
  String inviteValid(String date, int count) {
    return 'Gültig bis $date für höchstens $count Geräte';
  }

  @override
  String get isShared =>
      'Auf dem Server gespeichert und auf allen Geräten gleich';

  @override
  String get join => 'Beitreten';

  @override
  String get joinHint =>
      'Scanne den QR-Code der Einladung oder gib den Code ein.';

  @override
  String get joinPrivacyHint =>
      'Nach dem Beitritt siehst du alles in dieser Gruppe, und alle darin sehen, was du dort einträgst.';

  @override
  String joinQuestion(String group) {
    return '„$group“ beitreten?';
  }

  @override
  String get joinTitle => 'Einer Gruppe beitreten';

  @override
  String get keepDeleted => 'Gelöscht lassen';

  @override
  String get keepTheirs => 'So lassen';

  @override
  String get kind => 'Art';

  @override
  String get kindCouple => 'Paar';

  @override
  String get kindEvent => 'Feier';

  @override
  String get kindHousehold => 'Haushalt';

  @override
  String get kindOfGroup => 'Symbol';

  @override
  String get kindOther => 'Anderes';

  @override
  String get kindTrip => 'Reise';

  @override
  String lastSynced(String time) {
    return 'Zuletzt abgeglichen $time';
  }

  @override
  String get leave => 'Verlassen';

  @override
  String get leaveGroup => 'Gruppe verlassen';

  @override
  String get leaveHint =>
      'Die Gruppe verschwindet von diesem Gerät. Deine Einträge bleiben für die anderen erhalten.';

  @override
  String get leaveOpenBalance => 'Du bist noch nicht ausgeglichen.';

  @override
  String leaveUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Änderungen von dir sind nicht bei den anderen angekommen. Sie gehen beim Verlassen verloren.',
      one:
          'Eine Änderung von dir ist nicht bei den anderen angekommen. Sie geht beim Verlassen verloren.',
    );
    return '$_temp0';
  }

  @override
  String lessFor(String name) {
    return 'Weniger für $name';
  }

  @override
  String get licenses => 'Lizenzen';

  @override
  String linePaid(String amount) {
    return 'bezahlt $amount';
  }

  @override
  String lineShare(String amount) {
    return 'Anteil $amount';
  }

  @override
  String get loadError => 'Das konnte nicht geladen werden.';

  @override
  String get loading => 'Wird geladen …';

  @override
  String get markPaid => 'Als bezahlt eintragen';

  @override
  String memberGets(String name, String amount) {
    return '$name bekommt $amount';
  }

  @override
  String memberOwes(String name, String amount) {
    return '$name zahlt noch $amount';
  }

  @override
  String memberSettled(String name) {
    return '$name ist ausgeglichen';
  }

  @override
  String memberUnsure(String name) {
    return '$name: Noch zählt nicht alles mit';
  }

  @override
  String get membersTitle => 'Personen';

  @override
  String get meObject => 'mich';

  @override
  String get missing => 'Fehlt noch';

  @override
  String missingRates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Bei $count Einträgen fehlt der Wechselkurs. Sie zählen noch nicht mit.',
      one: 'Bei einem Eintrag fehlt der Wechselkurs. Er zählt noch nicht mit.',
    );
    return '$_temp0';
  }

  @override
  String get modeAmounts => 'Beträge';

  @override
  String get modeEqual => 'Gleich';

  @override
  String get modePercent => 'Prozent';

  @override
  String get modeShares => 'Anteile';

  @override
  String moreFor(String name) {
    return 'Mehr für $name';
  }

  @override
  String get name => 'Name';

  @override
  String nameAndYou(String name) {
    return '$name (du)';
  }

  @override
  String get nameHint =>
      'Wird dir in neuen Gruppen als dein Name vorgeschlagen';

  @override
  String get nameNeeded => 'Gib einen Namen ein.';

  @override
  String get nameTaken => 'Diesen Namen gibt es in der Gruppe schon.';

  @override
  String get needsYou => 'Bitte ansehen';

  @override
  String get newDevice => 'Neues Telefon';

  @override
  String get newExpense => 'Neue Ausgabe';

  @override
  String get newGroup => 'Neue Gruppe';

  @override
  String get next => 'Weiter';

  @override
  String get noAccess => 'Du hast keinen Zugriff mehr auf diese Gruppe.';

  @override
  String get nobodyPaid => 'Niemand hat bezahlt';

  @override
  String get nobodyTakesPart => 'Mindestens eine Person muss mitmachen.';

  @override
  String get noConnection =>
      'Keine Verbindung zum Server. Versuch es später noch einmal.';

  @override
  String get noEntriesYet => 'Es gibt noch keine Einträge.';

  @override
  String get noExpenses =>
      'Noch nichts eingetragen. Fang mit der ersten Ausgabe an.';

  @override
  String get noGroups => 'Noch keine Gruppen';

  @override
  String get noGroupsHint =>
      'Lege eine Gruppe für eine Reise oder die WG an, oder tritt mit einer Einladung bei.';

  @override
  String get noLongerShared =>
      'Du hast keinen Zugriff mehr auf diese Gruppe. Der letzte Stand bleibt hier lesbar.';

  @override
  String get notAnInvite => 'Das ist keine Einladung für Split Genesis.';

  @override
  String get notANumber => 'Keine Zahl';

  @override
  String get notChosenYet => 'Hat noch keinen Namen gewählt';

  @override
  String get note => 'Notiz';

  @override
  String get noteGet => 'bekommst du';

  @override
  String get noteOwe => 'zahlst du noch';

  @override
  String get noteSettled => 'ausgeglichen';

  @override
  String get nothingFound => 'Nichts gefunden';

  @override
  String get notInTheList => 'Ich stehe nicht in der Liste';

  @override
  String get notSaved =>
      'Das Speichern hat nicht geklappt. Prüfe den freien Speicher des Telefons und versuch es noch einmal.';

  @override
  String get notSentYet => 'Noch nicht übertragen';

  @override
  String get offlineNever =>
      'Nicht verbunden. Diese Gruppe wurde noch nie abgeglichen.';

  @override
  String offlineSince(String time) {
    return 'Nicht verbunden. Stand: $time';
  }

  @override
  String get onlyBackUp => 'Nur sichern, ohne jemanden einzuladen';

  @override
  String onlyFor(String name) {
    return 'nur für $name';
  }

  @override
  String get onlyMine => 'Nur meine';

  @override
  String get onlyOnePaid => 'Nur eine Person hat bezahlt';

  @override
  String get onlyOnThisDevice => 'Nur auf diesem Gerät';

  @override
  String get onlyOnThisDeviceHint =>
      'Nichts davon liegt auf einem Server. Tippe, um sie zu teilen oder zu sichern.';

  @override
  String get openInvites => 'Offene Einladungen';

  @override
  String get otherDetails => 'andere Angaben';

  @override
  String get otherPayment => 'Andere Zahlung eintragen';

  @override
  String get otherPeople => 'andere Personen machen mit';

  @override
  String get otherSplit => 'anders aufgeteilt';

  @override
  String get owner => 'verwaltet die Gruppe';

  @override
  String get ownShare => 'eigener Anteil';

  @override
  String paidBy(String names) {
    return 'bezahlt von $names';
  }

  @override
  String get paidMany => 'haben bezahlt';

  @override
  String get paidOne => 'hat bezahlt';

  @override
  String get paidYou => 'hast bezahlt';

  @override
  String get partOfIt => 'Anderer Betrag';

  @override
  String get paused => 'Pausiert';

  @override
  String get payment => 'Zahlung';

  @override
  String paymentOf(String amount) {
    return 'die Zahlung über $amount';
  }

  @override
  String get paymentSaved => 'Zahlung eingetragen';

  @override
  String paymentTitle(String from, String to) {
    return '$from an $to';
  }

  @override
  String pays(String from, String to, String amount) {
    return '$from zahlt $to $amount';
  }

  @override
  String paysYou(String from, String amount) {
    return '$from zahlt dir $amount';
  }

  @override
  String get pdfHint => 'Zum Lesen und Drucken, mit Salden';

  @override
  String people(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen',
      one: '1 Person',
    );
    return '$_temp0';
  }

  @override
  String personNumber(int number) {
    return 'Person $number';
  }

  @override
  String get pleaseCheck => 'Bitte prüfen';

  @override
  String get privacy => 'Datenschutz';

  @override
  String get privacyDelete =>
      'Verlässt du eine Gruppe, verliert dieses Gerät den Zugriff. Verlässt die letzte Person eine Gruppe, wird sie auf dem Server gelöscht. In den Einstellungen kannst du alle deine Daten auf dem Server löschen.';

  @override
  String get privacyDeleteTitle => 'Löschen';

  @override
  String get privacyLead => 'Kein Konto, keine Werbung, keine Auswertung';

  @override
  String get privacyLocal =>
      'Eine Gruppe liegt zuerst nur auf diesem Gerät. Nichts davon wird übertragen, bis du jemanden einlädst oder die Sicherung einschaltest.';

  @override
  String get privacyLocalTitle => 'Auf deinem Gerät';

  @override
  String get privacyNone =>
      'Deine IBAN bleibt auf diesem Gerät. Die Kamera wird nur zum Scannen von Einladungen benutzt. Die App liest keine Kontakte, kennt deinen Standort nicht und enthält keine Analysewerkzeuge.';

  @override
  String get privacyNoneTitle => 'Was die App nicht tut';

  @override
  String get privacyRates =>
      'Für Ausgaben in anderer Währung fragt die App bei frankfurter.dev die Kurse des Tages ab. Übertragen werden nur das Datum und wie bei jeder Verbindung deine IP-Adresse. Keine Beträge, keine Namen.';

  @override
  String get privacyRatesTitle => 'Wechselkurse';

  @override
  String get privacyShared =>
      'Bei einer geteilten Gruppe liegen Gruppenname, Namen der Personen, Ausgaben, Zahlungen und Notizen auf dem Server. Lesen können das alle mit Zugriff auf die Gruppe und wer den Server betreibt. Statt eines Kontos gibt es eine zufällige Kennung ohne Namen und E-Mail-Adresse. Beim Anmelden speichert der Server deine IP-Adresse und die Kennung der App.';

  @override
  String get privacySharedTitle => 'In geteilten Gruppen';

  @override
  String get qrCode => 'QR-Code der Einladung';

  @override
  String quoted(String text) {
    return '„$text“';
  }

  @override
  String rateFrom(String date) {
    return 'Kurs vom $date';
  }

  @override
  String get rateHint => 'Zum Beispiel der Kurs aus deiner Kartenabrechnung';

  @override
  String get rateInvalid => 'Gib eine Zahl über null ein.';

  @override
  String get rateManual => 'eigener Kurs';

  @override
  String get rateMissing => 'Kurs fehlt';

  @override
  String get rateMissingLong =>
      'Der Wechselkurs fehlt. Bis dahin zählt das hier nicht mit.';

  @override
  String get rateNotFound =>
      'Kein Wechselkurs gefunden. Gib ihn selbst ein oder speichere ohne und trag ihn später nach.';

  @override
  String get rateTooLarge =>
      'Mit diesem Kurs wird der Betrag unsinnig groß. Prüfe den Kurs.';

  @override
  String recovered(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Gruppen sind wieder da',
      one: 'Eine Gruppe ist wieder da',
      zero: 'Keine weiteren Gruppen gefunden',
    );
    return '$_temp0';
  }

  @override
  String get recoveryCode => 'Wiederherstellungscode';

  @override
  String get recoveryKeep =>
      'Heb ihn auf wie ein Passwort: Wer ihn hat, kann deine geteilten Gruppen öffnen. Er gilt, bis du einen neuen erstellst. Gruppen, die nur auf diesem Gerät liegen, sind nicht dabei.';

  @override
  String get recoveryNothing =>
      'Bisher liegen alle Gruppen nur auf diesem Gerät. Sichere erst eine: Gruppe öffnen, dann „Einladen“.';

  @override
  String get refund => 'Geld zurück';

  @override
  String refused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Änderungen hat der Server nicht angenommen. Öffne sie und speichere sie noch einmal.',
      one:
          'Eine Änderung hat der Server nicht angenommen. Öffne sie und speichere sie noch einmal.',
    );
    return '$_temp0';
  }

  @override
  String get refusedThis =>
      'Der Server hat diese Fassung nicht angenommen. Die anderen sehen sie noch nicht. Bearbeite sie und speichere noch einmal.';

  @override
  String get remind => 'Erinnerung schicken';

  @override
  String reminder(String from, String amount, String to, String group) {
    return 'Hallo $from, für „$group“ sind noch $amount an $to offen.';
  }

  @override
  String get remove => 'Entfernen';

  @override
  String removed(String name) {
    return '$name wurde entfernt';
  }

  @override
  String removedStillAccess(String name) {
    return '$name wurde entfernt. Den Zugriff beendet unter „Einladen“, wer die Gruppe verwaltet.';
  }

  @override
  String get removeFromGroup => 'Aus der Gruppe entfernen';

  @override
  String get removeHint => 'Einträge und Saldo bleiben';

  @override
  String get rename => 'Namen ändern';

  @override
  String get repeat => 'Wiederholen';

  @override
  String get repeatHint =>
      'Die Ausgabe wird an jedem Termin neu eingetragen. Pausieren kannst du sie in den Gruppeneinstellungen.';

  @override
  String get repeatNever => 'Nicht wiederholen';

  @override
  String get repetitions => 'Wiederkehrende Ausgaben';

  @override
  String get restore => 'Zurückholen';

  @override
  String get restored => 'Zurückgeholt';

  @override
  String reviewImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Ausgaben aus der alten App-Version gingen nicht auf. Bitte prüfe sie.',
      one:
          'Eine Ausgabe aus der alten App-Version ging nicht auf. Bitte prüfe sie.',
    );
    return '$_temp0';
  }

  @override
  String get reviewThis =>
      'In der alten App-Version ergaben die Anteile dieser Ausgabe nicht den Betrag. Prüfe die Aufteilung und speichere.';

  @override
  String get revoke => 'Zurückziehen';

  @override
  String get sameNameTwice => 'mehrere Personen nutzen diesen Namen';

  @override
  String get save => 'Speichern';

  @override
  String saveAmount(String amount) {
    return '$amount speichern';
  }

  @override
  String scaleRow(String text) {
    return '$text. Zeigt, warum.';
  }

  @override
  String get scan => 'QR-Code scannen';

  @override
  String get scanHint => 'Halte die Kamera auf den QR-Code der Einladung.';

  @override
  String get search => 'Suchen';

  @override
  String get searchCurrency => 'Währung suchen';

  @override
  String get searchHint => 'Titel, Person, Betrag';

  @override
  String get sendInvite => 'Einladung schicken';

  @override
  String get settings => 'Einstellungen';

  @override
  String get settleUp => 'Ausgleichen';

  @override
  String get severalPaid => 'Mehrere haben bezahlt';

  @override
  String get sharedElsewhere =>
      'Diese Gruppe wurde schon von einem anderen Gerät geteilt, und dieses hier hat keinen Zugriff darauf. Lass dich einladen oder führe sie als eigene Kopie weiter.';

  @override
  String get sharingUnavailable =>
      'Teilen ist in dieser Version nicht eingerichtet';

  @override
  String get sharingUnavailableHint =>
      'Alles andere funktioniert. Die Gruppe bleibt auf diesem Gerät.';

  @override
  String get show => 'Ansehen';

  @override
  String get showGiroCode => 'QR-Code zum Überweisen';

  @override
  String get signedOut =>
      'Dieses Telefon hat den Zugang zu deinen geteilten Gruppen verloren. Hier ist nichts gelöscht. Gib deinen Wiederherstellungscode ein. Ohne Code führst du die Gruppen als eigene Kopien weiter und lässt dich danach neu einladen.';

  @override
  String get signedOutShort =>
      'Dieses Telefon hat den Zugang verloren. Gib zuerst deinen Wiederherstellungscode ein.';

  @override
  String since(String date) {
    return 'seit $date';
  }

  @override
  String get somebody => 'Jemand';

  @override
  String spentTogether(String amount) {
    return '$amount zusammen ausgegeben';
  }

  @override
  String splitHow(String text) {
    return 'Aufgeteilt $text';
  }

  @override
  String get splitTitle => 'Wer macht mit?';

  @override
  String get statistics => 'Statistik';

  @override
  String stillMissing(String amount) {
    return 'Es fehlen noch $amount';
  }

  @override
  String get stopRepetition => 'Wiederholung löschen?';

  @override
  String get stopRepetitionHint => 'Schon eingetragene Ausgaben bleiben.';

  @override
  String get storage => 'Speicherort';

  @override
  String get sumPaid => 'Bezahlt';

  @override
  String get sumPayments => 'Zahlungen';

  @override
  String get sumShare => 'Eigener Anteil';

  @override
  String get syncing => 'Gleicht ab …';

  @override
  String get theGroup => 'die Gruppe';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeSystem => 'Automatisch';

  @override
  String get theRepetition => 'eine Wiederholung';

  @override
  String get theRest => 'Der Rest';

  @override
  String get thisDevice => 'dieses Gerät';

  @override
  String get titleField => 'Titel';

  @override
  String get today => 'Heute';

  @override
  String tooMuch(String amount) {
    return '$amount zu viel';
  }

  @override
  String get total => 'Summe';

  @override
  String totalGet(String amount) {
    return 'Du bekommst insgesamt $amount';
  }

  @override
  String totalOwe(String amount) {
    return 'Du zahlst insgesamt noch $amount';
  }

  @override
  String get transfersHint =>
      'So braucht es möglichst wenige Zahlungen. An den Salden ändert das nichts.';

  @override
  String transfersNeeded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zahlungen gleichen alles aus',
      one: 'Eine Zahlung gleicht alles aus',
    );
    return '$_temp0';
  }

  @override
  String get trash => 'Gelöschte Einträge';

  @override
  String get trashEmpty => 'Nichts gelöscht';

  @override
  String get tryAgain => 'Noch einmal versuchen';

  @override
  String get undo => 'Rückgängig';

  @override
  String unreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Einträge stammen aus einer neueren App-Version und fehlen hier. Aktualisiere die App.',
      one:
          'Ein Eintrag stammt aus einer neueren App-Version und fehlt hier. Aktualisiere die App.',
    );
    return '$_temp0';
  }

  @override
  String get usedOnOtherDevice => 'Schon auf einem anderen Gerät benutzt';

  @override
  String usedTimes(int uses, int max) {
    return '$uses von $max Mal benutzt';
  }

  @override
  String get useMine => 'Meine Fassung nehmen';

  @override
  String get useRecovery => 'Wiederherstellungscode einlösen';

  @override
  String get useRecoveryHint =>
      'Holt die Gruppen von deinem alten Telefon zurück';

  @override
  String validUntil(String date) {
    return 'Gültig bis $date';
  }

  @override
  String valueFor(String name) {
    return 'Wert für $name';
  }

  @override
  String waiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Änderungen werden übertragen',
      one: '1 Änderung wird übertragen',
    );
    return '$_temp0';
  }

  @override
  String waitingOffline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Änderungen warten auf eine Verbindung',
      one: '1 Änderung wartet auf eine Verbindung',
    );
    return '$_temp0';
  }

  @override
  String get wasKept => 'nicht entfernt';

  @override
  String get wasRemoved => 'entfernt';

  @override
  String get welcomeExact =>
      'Jeder Cent geht auf, und du siehst, warum jemand etwas schuldet.';

  @override
  String get welcomeNoAccount =>
      'Kein Konto, keine Tagesgrenze, keine Werbung.';

  @override
  String get welcomeOffline =>
      'Funktioniert ohne Netz. Geteilte Gruppen gleichen sich später ab.';

  @override
  String get welcomeTitle => 'Kosten teilen, ohne zu rechnen';

  @override
  String get whatFor => 'Wofür? (freiwillig)';

  @override
  String get whoAreYou => 'Wer bist du?';

  @override
  String get whoAreYouHint =>
      'Wähle deinen Namen, damit die App zeigt, was du bekommst oder noch zahlst.';

  @override
  String get whoGot => 'Wer hat das Geld bekommen?';

  @override
  String get whoHasAccess => 'Wer Zugriff hat';

  @override
  String get whoIsIn => 'Wer ist dabei?';

  @override
  String get whoPaid => 'Wer hat bezahlt?';

  @override
  String get whyHint =>
      'So kommt der Saldo zustande. Tippe auf eine Zeile für mehr.';

  @override
  String get withoutYou => 'ohne dich';

  @override
  String get yesterday => 'Gestern';

  @override
  String get you => 'Du';

  @override
  String get youElsewhere => 'Dein anderes Gerät';

  @override
  String youGet(String amount) {
    return 'Du bekommst $amount';
  }

  @override
  String get youObject => 'dich';

  @override
  String youOwe(String amount) {
    return 'Du zahlst noch $amount';
  }

  @override
  String youPay(String name, String amount) {
    return 'Du zahlst $name $amount';
  }

  @override
  String get yourIban => 'Deine IBAN';

  @override
  String get yourName => 'Dein Name';

  @override
  String yourShare(String amount) {
    return 'Dein Anteil $amount';
  }

  @override
  String yourVersion(String text) {
    return 'Deine Fassung: $text';
  }

  @override
  String get youSettled => 'Du bist ausgeglichen';

  @override
  String get youUnsure => 'Noch zählt nicht alles mit';
}
