import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/context.dart';
import '../../domain/group_data.dart';
import 'export_table.dart';
import 'pdf_report.dart';

/// Asks for the format and hands the file to the share sheet.
Future<void> showExport(BuildContext context, GroupData g) async {
  final l = context.l10n;
  final box = context.findRenderObject() as RenderBox?;
  final origin =
      box == null ? null : box.localToGlobal(Offset.zero) & const Size(1, 1);
  final format = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    builder:
        (context) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            ListTile(
              title: const Text('CSV'),
              subtitle: Text(l.csvHint),
              onTap: () => Navigator.pop(context, 'csv'),
            ),
            ListTile(
              title: const Text('PDF'),
              subtitle: Text(l.pdfHint),
              onTap: () => Navigator.pop(context, 'pdf'),
            ),
          ],
        ),
  );
  if (format == null || !context.mounted) return;
  final table = ExportTable.of(g, l, context.money);
  final Uint8List bytes;
  if (format == 'csv') {
    bytes = utf8.encode(table.toCsv());
  } else {
    Future<ByteData> font(String name) =>
        rootBundle.load('assets/fonts/$name.ttf');
    final fonts = (
      regular: await font('Roboto-Regular'),
      bold: await font('Roboto-Bold'),
      arabic: await font('NotoSansArabic-Regular'),
    );
    bytes = await Isolate.run(() => buildPdf(table, fonts));
  }
  final folder = await getTemporaryDirectory();
  final file = File(p.join(folder.path, '${fileName(g.info.name)}.$format'));
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles([XFile(file.path)], sharePositionOrigin: origin);
}

/// Group names can contain anything, file names cannot.
String fileName(String name) {
  final safe = name.replaceAll(RegExp(r'[\x00-\x1f\\/:*?"<>|.]+'), ' ').trim();
  if (safe.isEmpty) return 'split-genesis';
  return String.fromCharCodes(safe.runes.take(60)).trim();
}
