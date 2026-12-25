import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/app/providers.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/groups/group_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../app/harness.dart';

/// How long a group with many expenses takes. The goal is 300 ms for 1,000
/// expenses on a phone. A computer is faster, so staying below the goal here
/// only notices when something becomes much slower.
void main() {
  test(
    'reading a group from the file and calculating its balances',
    () async {
      sqfliteFfiInit();
      final dir = Directory.systemTemp.createTempSync('speed');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = Store(
        await LocalDb.open(
          factory: databaseFactoryFfi,
          path: '${dir.path}/speed.db',
        ),
      );
      addTearDown(store.close);

      for (final n in [100, 1000, 10000]) {
        await store.createGroup(
          id: 'g$n',
          myMemberId: 'a',
          writes: [
            Write(
              EntryType.group,
              'g$n',
              GroupInfo(id: 'g$n', name: 'Group $n', currency: 'EUR').toJson(),
            ),
            for (final p in _people)
              Write(EntryType.member, p, Member(id: p, name: p).toJson()),
            for (var i = 0; i < n; i++) _expense(i, _people),
          ],
        );
      }
      for (final n in [100, 1000, 10000]) {
        final times = <int>[];
        for (var run = 0; run < 7; run++) {
          final container = ProviderContainer(
            overrides: [storeProvider.overrideWithValue(store)],
          );
          final watch = Stopwatch()..start();
          final group = await container.read(groupProvider('g$n').future);
          times.add(watch.elapsedMicroseconds);
          expect(group!.ledger.balances.values.reduce((a, b) => a + b), 0);
          container.dispose();
        }
        times.sort();
        String ms(int i) => (times[i] / 1000).toStringAsFixed(1);
        // ignore: avoid_print
        print('$n expenses: median ${ms(3)} ms, ${ms(0)} to ${ms(6)}');
        if (n == 1000) expect(times[3], lessThan(300000));
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets('showing a group with 1,000 expenses', (tester) async {
    sqfliteFfiInit();
    final app = await AppHarness.start(
      tester,
      prepare:
          (store) => store.createGroup(
            id: 'g',
            myMemberId: 'a',
            writes: [
              Write(
                EntryType.group,
                'g',
                const GroupInfo(
                  id: 'g',
                  name: 'Group',
                  currency: 'EUR',
                ).toJson(),
              ),
              for (final p in _people)
                Write(EntryType.member, p, Member(id: p, name: p).toJson()),
              for (var i = 0; i < 1000; i++) _expense(i, _people),
            ],
          ),
    );
    final times = <int>[];
    for (var run = 0; run < 7; run++) {
      final watch = Stopwatch()..start();
      await app.open(const GroupScreen(groupId: 'g'));
      times.add(watch.elapsedMilliseconds);
      expect(find.byType(GroupScreen), findsOneWidget);
      await app.back();
    }
    times.sort();
    // Every picture of the transition counts, in the slow test mode.
    // ignore: avoid_print
    print('screen: median ${times[3]} ms, ${times.first} to ${times.last}');
    expect(times[3], lessThan(2000));
  });
}

const _people = ['a', 'b', 'c', 'd', 'e', 'f'];

Write _expense(int i, List<String> people) {
  final share = 100 + (i * 37) % 1500;
  return Write(
    EntryType.expense,
    'e$i',
    Expense(
      id: 'e$i',
      title: 'Expense $i',
      amount: share * people.length,
      currency: 'EUR',
      date: DateTime(2026).add(Duration(hours: i)),
      payers: {people[i % people.length]: share * people.length},
      mode: SplitMode.equal,
      inputs: {for (final p in people) p: 1},
      shares: {for (final p in people) p: share},
    ).toJson(),
  );
}
