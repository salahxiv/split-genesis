import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'export_table.dart';

typedef ReportFonts = ({ByteData regular, ByteData bold, ByteData arabic});

/// The fonts have no emoji. Without them a title is still a title, with them it
/// would have boxes in it.
final _emoji = RegExp(
  r'(?![©®™])\p{Extended_Pictographic}|[\u{1F1E6}-\u{1F1FF}\u{1F3FB}-\u{1F3FF}\u{FE0F}\u{200D}]',
  unicode: true,
);
final _rightToLeft = RegExp('[\u0590-\u08ff\ufb1d-\ufeff]');
const _letters = '[\u0600-\u08ff\ufb50-\ufeff]+';
final _arabicWords = RegExp('$_letters(?: +$_letters)*');

/// Balances, open payments and all entries on A4.
Future<Uint8List> buildPdf(ExportTable t, ReportFonts fonts) {
  final arabic = pw.Font.ttf(fonts.arabic);
  final document = pw.Document(
    title: t.title,
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(fonts.regular),
      bold: pw.Font.ttf(fonts.bold),
      fontFallback: [arabic],
    ),
  );
  final arabicStyle = pw.TextStyle(fontNormal: arabic, fontBold: arabic);
  pw.Widget text(
    String s, {
    double size = 10,
    bool bold = false,
    bool end = false,
  }) {
    // The fallback font is chosen letter by letter, and single letters are not
    // joined. So Arabic words get their font as a whole.
    final parts = <pw.InlineSpan>[];
    s
        .replaceAll(_emoji, '')
        .trim()
        .splitMapJoin(
          _arabicWords,
          onMatch: (m) {
            parts.add(pw.TextSpan(text: m[0], style: arabicStyle));
            return '';
          },
          onNonMatch: (other) {
            if (other.isNotEmpty) parts.add(pw.TextSpan(text: other));
            return '';
          },
        );
    return pw.RichText(
      textAlign: end ? pw.TextAlign.right : pw.TextAlign.left,
      textDirection:
          _rightToLeft.hasMatch(s)
              ? pw.TextDirection.rtl
              : pw.TextDirection.ltr,
      text: pw.TextSpan(
        children: parts,
        style: pw.TextStyle(
          fontSize: size,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  pw.Widget heading(String s) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
    child: text(s, size: 13, bold: true),
  );
  const line = pw.TableBorder(
    horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
    bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
  );
  pw.TableRow row(List<String> cells, {bool bold = false}) => pw.TableRow(
    children: [
      for (final (i, c) in cells.indexed)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 3),
          child: text(c, bold: bold, end: i == cells.length - 1),
        ),
    ],
  );

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      maxPages: 10000,
      footer:
          (c) => pw.Align(
            alignment: pw.Alignment.centerRight,
            child: text('${c.pageNumber}/${c.pagesCount}', size: 9),
          ),
      build:
          (_) => [
            text(t.title, size: 22, bold: true),
            heading(t.balancesTitle),
            pw.Table(
              border: line,
              children: [for (final b in t.balances) row(b)],
            ),
            if (t.transfers.isNotEmpty) ...[
              heading(t.transfersTitle),
              for (final s in t.transfers)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: text(s),
                ),
            ],
            heading(t.entriesTitle),
            pw.Table(
              border: line,
              columnWidths: const {
                0: pw.FixedColumnWidth(66),
                1: pw.FlexColumnWidth(3),
                2: pw.FlexColumnWidth(2),
                3: pw.FixedColumnWidth(90),
              },
              children: [
                row(t.shortHeader, bold: true),
                for (final r in t.shortRows) row(r),
              ],
            ),
          ],
    ),
  );
  return document.save();
}
