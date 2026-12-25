import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/exchange_rate.dart';
import 'package:split_genesis/core/money/money_format.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/expenses/expense_draft.dart';

Entry entry(EntryType type, String id, Json payload, {int day = 1}) => Entry(
  type: type,
  id: id,
  payload: payload,
  deleted: false,
  version: 0,
  changeId: 'c-$id',
  dirty: false,
  rejected: null,
  createdAt: DateTime.utc(2026, 12, day),
  updatedAt: DateTime.utc(2026, 12, day),
);

GroupData group({String? me = 'anna', bool benRemoved = false}) =>
    GroupData.build(
      GroupRow(
        id: 'g',
        myMemberId: me,
        syncState: GroupSyncState.local,
        cursor: 0,
        lastSyncedAt: null,
        syncError: null,
        createdAt: DateTime.utc(2026, 12, 1),
      ),
      [
        entry(
          EntryType.group,
          'g',
          const GroupInfo(id: 'g', name: 'Trip', currency: 'EUR').toJson(),
        ),
        for (final m in ['anna', 'ben', 'cem'])
          entry(
            EntryType.member,
            m,
            Member(id: m, name: m, removed: m == 'ben' && benRemoved).toJson(),
          ),
      ],
      const [],
    );

void type(ExpenseDraft d, String amount) =>
    d.input = AmountInput.of(MoneyFormat('de').parse(amount, d.currency)!, 2);

int sum(Map<String, int> m) => m.values.fold(0, (a, b) => a + b);

void main() {
  test('the usual case needs only the amount', () {
    final d = ExpenseDraft.create(group(), today: DateTime(2026, 12, 24, 23));
    expect(d.canSave, isFalse);
    type(d, '10,00');
    expect(d.canSave, isTrue);
    final e = d.build();
    expect(e.payers, {'anna': 1000});
    expect(e.shares.keys, unorderedEquals(['anna', 'ben', 'cem']));
    expect(sum(e.shares), 1000);
    expect(e.date, DateTime(2026, 12, 24));
    expect(e.rate, isNull);
  });

  test('opening and saving without a change changes nothing', () {
    // The old app turned 100 EUR paid by two people into 100 USD paid by one.
    final e = Expense(
      id: 'e1',
      title: 'Hotel',
      category: 'accommodation',
      note: 'two nights',
      amount: 10000,
      currency: 'USD',
      rate: ExchangeRate(
        from: 'USD',
        to: 'EUR',
        value: '0.8',
        source: 'manual',
        date: DateTime(2026, 12, 20),
      ),
      date: DateTime(2026, 12, 20),
      payers: const {'anna': 6000, 'ben': 4000},
      mode: SplitMode.percent,
      inputs: const {'anna': 5000, 'ben': 2500, 'cem': 2500},
      shares: const {'anna': 5000, 'ben': 2500, 'cem': 2500},
      isRefund: true,
      recurringId: 'r1',
    );
    expect(ExpenseDraft.edit(group(), e).build().toJson(), e.toJson());
  });

  test('an untouched split keeps the extra cent where it is', () {
    for (final shares in [
      {'anna': 51, 'ben': 50},
      {'anna': 50, 'ben': 51},
    ]) {
      final e = Expense(
        id: 'from-a-repetition',
        amount: 101,
        currency: 'EUR',
        date: DateTime(2026, 12, 20),
        payers: const {'anna': 101},
        mode: SplitMode.equal,
        inputs: const {'anna': 1, 'ben': 1},
        shares: shares,
      );
      final d = ExpenseDraft.edit(group(), e)..note = 'corrected';
      expect(d.build().shares, shares);
      type(d, '3,00');
      expect(d.build().shares, {'anna': 150, 'ben': 150});
    }
  });

  test('changing the mode keeps the amounts', () {
    final d = ExpenseDraft.create(group());
    type(d, '100,00');
    d.setMode(SplitMode.shares);
    d.setInput('anna', 2);
    expect(d.shares, {'anna': 5000, 'ben': 2500, 'cem': 2500});
    d.setMode(SplitMode.exact);
    expect(d.shares, {'anna': 5000, 'ben': 2500, 'cem': 2500});
    d.setMode(SplitMode.percent);
    expect(d.inputs, {'anna': 5000, 'ben': 2500, 'cem': 2500});
    d.setMode(SplitMode.equal);
    expect(sum(d.shares), 10000);
    expect(d.canSave, isTrue);
  });

  test('amounts that do not add up cannot be saved', () {
    final d = ExpenseDraft.create(group());
    type(d, '30,00');
    d.setMode(SplitMode.exact);
    d.setInput('anna', 500);
    expect(d.canSave, isFalse);
    expect((d.split as SplitMismatch).missing, 500);
    d.setInput('ben', 1500);
    expect(d.canSave, isTrue);
    type(d, '31,00');
    expect(d.canSave, isFalse, reason: 'the total was changed afterwards');
  });

  test('several payers', () {
    final d = ExpenseDraft.create(group());
    type(d, '50,00');
    d.setSeveralPayers();
    expect(d.canSave, isTrue);
    d.setPayerAmount('anna', 2000);
    expect(d.payersMissing, 3000);
    expect(d.canSave, isFalse);
    d.setPayerAmount('ben', 3000);
    expect(d.build().payers, {'anna': 2000, 'ben': 3000});
    d.setPayer('cem');
    expect(d.build().payers, {'cem': 5000});
  });

  test('leaving people out', () {
    final d = ExpenseDraft.create(group());
    type(d, '9,00');
    d.setParticipant('cem', false);
    expect(d.build().shares, {'anna': 450, 'ben': 450});
    d
      ..setParticipant('anna', false)
      ..setParticipant('ben', false);
    expect(d.canSave, isFalse);
    d.setParticipant('cem', true);
    expect(d.build().shares, {'cem': 900});
  });

  test('people with zero are not stored as participants', () {
    final d = ExpenseDraft.create(group());
    type(d, '9,00');
    d
      ..setMode(SplitMode.shares)
      ..setInput('cem', 0);
    final e = d.build();
    expect(e.shares.keys, unorderedEquals(['anna', 'ben']));
    expect(e.inputs.keys, unorderedEquals(['anna', 'ben']));
  });

  test('another currency needs a rate and drops the old one', () {
    final d = ExpenseDraft.create(group());
    type(d, '12,50');
    ExchangeRate rate(String from, String value) => ExchangeRate(
      from: from,
      to: 'EUR',
      value: value,
      source: 'test',
      date: DateTime(2026),
    );
    d
      ..setCurrency('USD')
      ..rate = rate('USD', '0.8');
    expect(d.converted, 1000);
    d.setCurrency('JPY');
    expect(d.amount, 12);
    expect(d.converted, isNull);
    // The answer for dollars arrives after yen were chosen.
    d.rate = rate('USD', '0.8');
    expect(d.rate, isNull);
    d.rate = rate('JPY', '999999999999');
    expect(d.canSave, isFalse, reason: 'mistyped');
    d.rate = null;
    expect(d.canSave, isTrue, reason: 'the rate can follow later');
    d.setCurrency('EUR');
    expect(d.converted, 1200);
  });

  test('who does not take part stays out, also before there is an amount', () {
    final d = ExpenseDraft.create(group())..setParticipant('cem', false);
    for (final mode in [
      SplitMode.exact,
      SplitMode.percent,
      SplitMode.shares,
      SplitMode.equal,
    ]) {
      d.setMode(mode);
    }
    type(d, '9,00');
    expect(d.build().shares, {'anna': 450, 'ben': 450});
  });

  /// Only Ben and Cem had dinner on the 5th. Dora came on the 7th.
  ExpenseDraft withDinner({
    SplitMode mode = SplitMode.equal,
    bool dora = false,
  }) {
    final trip = group();
    return ExpenseDraft.create(
      GroupData.build(trip.row, [
        for (final m in trip.members.values)
          entry(EntryType.member, m.id, m.toJson()),
        if (dora)
          entry(
            EntryType.member,
            'dora',
            const Member(id: 'dora', name: 'dora').toJson(),
            day: 7,
          ),
        entry(
          EntryType.expense,
          'dinner',
          Expense(
            id: 'dinner',
            title: 'Dinner',
            category: 'food',
            amount: 900,
            currency: 'EUR',
            date: DateTime(2026, 12, 5),
            payers: const {'ben': 900},
            mode: mode,
            inputs: const {'ben': 1, 'cem': 2},
            shares: const {'ben': 300, 'cem': 600},
          ).toJson(),
          day: 5,
        ),
      ], const []),
    );
  }

  ExpenseItem dinner(ExpenseDraft d) => d.group.item('dinner')! as ExpenseItem;

  test('an earlier expense: takes over the split as well', () {
    final d = withDinner(mode: SplitMode.shares);
    d.repeatFrom(dinner(d));
    expect((d.title, d.category), ('Dinner', 'food'));
    expect(d.mode, SplitMode.shares);
    expect(d.inputs, {'ben': 1, 'cem': 2});
  });

  test('an earlier expense: keeps the split somebody has chosen already', () {
    final d = withDinner()..setParticipant('cem', false);
    final before = Map.of(d.inputs);
    d.repeatFrom(dinner(d));
    expect(d.title, 'Dinner');
    expect(d.inputs, before);
  });

  test('an earlier expense: whoever came later takes part', () {
    final d = withDinner(dora: true);
    d.repeatFrom(dinner(d));
    expect(d.inputs.keys, unorderedEquals(['ben', 'cem', 'dora']));
    // Nobody knows which share would be right for the new one.
    final shares = withDinner(dora: true, mode: SplitMode.shares);
    shares.repeatFrom(dinner(shares));
    expect(shares.mode, SplitMode.equal);
    expect(shares.inputs, hasLength(4));
  });

  test('without knowing who I am the first person pays', () {
    expect(ExpenseDraft.create(group(me: null)).payer, 'anna');
  });

  test('former members only appear where they already take part', () {
    final g = group(benRemoved: true);
    final d = ExpenseDraft.create(g);
    expect(d.people.map((m) => m.id), ['anna', 'cem']);
    type(d, '9,00');
    expect(d.build().shares.keys, isNot(contains('ben')));
    final old = Expense(
      id: 'old',
      amount: 900,
      currency: 'EUR',
      date: DateTime(2026, 12, 1),
      payers: const {'ben': 900},
      mode: SplitMode.equal,
      inputs: const {'ben': 1, 'cem': 1},
      shares: const {'ben': 450, 'cem': 450},
    );
    expect(ExpenseDraft.edit(g, old).people.map((m) => m.id), [
      'anna',
      'ben',
      'cem',
    ]);
  });
}
