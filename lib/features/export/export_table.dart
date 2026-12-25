import '../../app/catalog.dart';
import '../../core/money/ledger.dart';
import '../../core/money/money_format.dart';
import '../../domain/group_data.dart';
import '../../l10n/app_localizations.dart';

/// Date, title, payer and amount. The title of a payment is a sentence of the
/// app with names in it, the one of an expense was typed.
typedef ShortRow = ({List<String> cells, bool titleIsSentence});

/// A group as plain rows, ready for a file. Holds only text, so it can be
/// sent to another isolate.
class ExportTable {
  const ExportTable({
    required this.title,
    required this.header,
    required this.rows,
    required this.separator,
    required this.balancesTitle,
    required this.balances,
    required this.transfersTitle,
    required this.transfers,
    required this.entriesTitle,
    required this.shortHeader,
    required this.shortRows,
  });

  factory ExportTable.of(GroupData g, AppLocalizations l, MoneyFormat money) {
    final members = [
      for (final m in g.members.values)
        if (!m.removed || (g.ledger.lines[m.id]?.isNotEmpty ?? false)) m,
    ];
    final lines = <String, Map<String, LedgerLine>>{};
    for (final MapEntry(:key, :value) in g.ledger.lines.entries) {
      for (final line in value) {
        (lines[line.sourceId] ??= {})[key] = line;
      }
    }
    // Spreadsheets only know the simple minus sign.
    String plain(int v, String currency) =>
        money.plain(v, currency).replaceAll('−', '-');
    String day(DateTime d) => d.toIso8601String().substring(0, 10);

    final rows = <List<String>>[];
    final shortRows = <ShortRow>[];
    for (final i in g.timeline.reversed) {
      final effects = [
        for (final m in members)
          if (lines[i.id]?[m.id] case final line?)
            plain(line.effect, g.currency)
          else
            '',
      ];
      switch (i) {
        case ExpenseItem(expense: final e):
          final category = categoryOf(e.category).label(l);
          final payers = e.payers.keys.map(g.name).join(', ');
          final amount = e.isRefund ? -e.amount : e.amount;
          rows.add([
            day(e.date),
            e.isRefund ? l.refund : l.expense,
            _safe(e.title.isEmpty ? category : e.title),
            category,
            _safe(payers),
            plain(amount, e.currency),
            e.currency,
            (e.rate?.value ?? '').replaceFirst('.', money.decimalSeparator),
            ...effects,
            _safe(e.note),
          ]);
          shortRows.add((
            cells: [
              day(e.date),
              e.title.isEmpty ? category : e.title,
              payers,
              money.format(amount, e.currency),
            ],
            titleIsSentence: false,
          ));
        case PaymentItem(payment: final p):
          final title = l.paymentTitle(g.name(p.from), g.name(p.to));
          rows.add([
            day(p.date),
            l.payment,
            _safe(title),
            '',
            _safe(g.name(p.from)),
            plain(p.amount, p.currency),
            p.currency,
            (p.rate?.value ?? '').replaceFirst('.', money.decimalSeparator),
            ...effects,
            _safe(p.note),
          ]);
          shortRows.add((
            cells: [
              day(p.date),
              title,
              g.name(p.from),
              money.format(p.amount, p.currency),
            ],
            titleIsSentence: true,
          ));
      }
    }
    return ExportTable(
      title: g.info.name,
      header: [
        l.date,
        l.kind,
        l.titleField,
        l.category,
        l.whoPaid,
        l.amount,
        l.currency,
        l.exchangeRate,
        for (final m in members) _safe('${m.name} (${g.currency})'),
        l.note,
      ],
      rows: rows,
      separator: money.decimalSeparator == ',' ? ';' : ',',
      balancesTitle: l.balances,
      balances: [
        for (final m in g.withBalance)
          [m.name, money.signed(g.balance(m.id), g.currency)],
      ],
      transfersTitle: l.settleUp,
      transfers: [
        for (final t in g.ledger.suggestTransfers())
          l.pays(
            g.name(t.from),
            g.name(t.to),
            money.format(t.amount, g.currency),
          ),
      ],
      entriesTitle: l.entries,
      shortHeader: [l.date, l.titleField, l.whoPaid, l.amount],
      shortRows: shortRows,
    );
  }

  final String title;
  final List<String> header;

  /// One row per entry, oldest first. The column of a member holds what the
  /// entry changes for that person; its sum is the balance.
  final List<List<String>> rows;
  final String separator;
  final String balancesTitle;
  final List<List<String>> balances;
  final String transfersTitle;
  final List<String> transfers;
  final String entriesTitle;
  final List<String> shortHeader;
  final List<ShortRow> shortRows;

  /// A title that starts like a formula would be run by a spreadsheet, and
  /// titles can come from other people.
  static String _safe(String text) =>
      text.startsWith(RegExp(r'\s*[=+\-@\t\r]')) ? "'$text" : text;

  static final _number = RegExp(r'^-?\d+([.,]\d+)?$');
  static final _plain = RegExp(r'^[\p{L}\p{N} .\-]*$', unicode: true);

  String toCsv() {
    // In quotes unless it is harmless whatever sign the program splits at.
    String cell(String text) =>
        _plain.hasMatch(text) ||
                (_number.hasMatch(text) && !text.contains(separator))
            ? text
            : '"${text.replaceAll('"', '""')}"';
    // The mark at the start tells Excel that this is UTF-8.
    return '\ufeff${[header, ...rows].map((r) => '${r.map(cell).join(separator)}\r\n').join()}';
  }
}
