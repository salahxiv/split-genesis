import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/context.dart';
import '../../widgets/common.dart';
import 'invite_code.dart';

/// Reads the QR code of an invitation and returns its code.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  var _done = false;
  var _otherCode = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _found(BarcodeCapture capture) {
    if (_done) return;
    for (final b in capture.barcodes) {
      final code = InviteCode.find(b.rawValue ?? '');
      if (code != null) {
        _done = true;
        Navigator.pop(context, code);
        return;
      }
    }
    if (!_otherCode) setState(() => _otherCode = true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.scan)),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            controller: _controller,
            onDetect: _found,
            errorBuilder:
                (context, error) => Center(
                  child: Marked(
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                        ? context.l10n.cameraDenied
                        : context.l10n.cameraProblem,
                  ),
                ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _otherCode ? context.l10n.notAnInvite : context.l10n.scanHint,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    ),
  );
}
