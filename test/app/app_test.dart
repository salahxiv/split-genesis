import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'harness.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('an equally split expense takes four taps from the start', (
    tester,
  ) async {
    final app = await AppHarness.start(tester, prepare: romeTrip);
    await app.picture('01-uebersicht');
    await app.tap('Rom 2026');
    await app.picture('02-gruppe');
    await app.tap('Ausgabe eintragen');
    await app.picture('03-editor-leer');
    await app.tap('9');
    await app.picture('04-editor');
    await app.tap('${eur('9,00')} speichern');
    await app.picture('05-gruppe-danach');

    final added = (await app.store.entries(
      'rome',
    )).where((e) => e.type == EntryType.expense && e.payload['amount'] == 900);
    expect(added.single.payload['shares'], {
      'anna': 300,
      'ben': 300,
      'cem': 300,
    });
    expect(added.single.payload['payers'], {'anna': 900});
  });

  testWidgets('shows why somebody owes something', (tester) async {
    final app = await AppHarness.start(tester, prepare: romeTrip);
    await app.tap('Rom 2026');
    await app.tap('Cem');
    await app.picture('06-warum');
    expect(find.text('Cem zahlt noch ${eur('70,17')}'), findsOneWidget);
    await app.tap('Hotel');
    await app.picture('07-ausgabe');
    expect(find.text(eur('240,00')), findsNWidgets(2));
  });

  testWidgets('settling up', (tester) async {
    final app = await AppHarness.start(tester, prepare: romeTrip);
    await app.tap('Rom 2026');
    await app.tap('Ausgleichen');
    await app.picture('08-ausgleich');
    await app.tap('Als bezahlt eintragen');
    await app.tap('Als bezahlt eintragen');
    await app.picture('09-ausgeglichen');
    expect(find.text('Alles ausgeglichen'), findsOneWidget);
  });

  testWidgets('a first group with two people', (tester) async {
    final app = await AppHarness.start(tester, settings: {});
    await app.picture('10-willkommen');
    await app.tap('Erste Gruppe anlegen');
    await app.type(find.widgetWithText(TextField, 'Name der Gruppe'), 'WG');
    await app.type(find.widgetWithText(TextField, 'Dein Name'), 'Mia');
    await app.type(find.widgetWithText(TextField, 'Person 2'), 'Jo');
    FocusManager.instance.primaryFocus?.unfocus();
    await app.picture('11-gruppe-anlegen');
    await app.tap('Gruppe anlegen');
    await app.picture('12-leere-gruppe');
    expect(find.text('Du bist ausgeglichen'), findsOneWidget);
    expect((await app.store.groups()).single.syncState.name, 'local');
  });
}
