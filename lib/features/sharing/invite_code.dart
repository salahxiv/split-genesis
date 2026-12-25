/// Invitation and recovery codes as people type, paste or scan them.
///
/// The alphabet has no I, L, O and U, so what looks alike means the same.
class InviteCode {
  static const length = 12;
  static const recoveryLength = 20;
  static final _link = RegExp(r'join/([0-9A-Za-z-]+)');
  static final _grouped = RegExp(
    r'\b[0-9A-Za-z]{4}-[0-9A-Za-z]{4}-[0-9A-Za-z]{4}\b',
  );

  /// Finds the code in a link, in a whole invitation message or in the bare
  /// code. Returns null if there is none.
  static String? find(String text) {
    final hit = _link.firstMatch(text)?[1] ?? _grouped.firstMatch(text)?[0];
    return normalize(hit ?? text, length);
  }

  static String? normalize(String text, int length) {
    final code = text
        .toUpperCase()
        .replaceAll(RegExp(r'[\s-]'), '')
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1');
    final valid = RegExp('^[0-9A-HJKMNP-TV-Z]{$length}\$').hasMatch(code);
    return valid ? code : null;
  }

  /// `ABCD-EFGH-JKMN`
  static String pretty(String code) => [
    for (var i = 0; i < code.length; i += 4)
      code.substring(i, i + 4 > code.length ? code.length : i + 4),
  ].join('-');

  static String link(String code) => 'splitgenesis://join/$code';

  static String? fromUri(Uri uri) {
    final isInvite =
        (uri.scheme == 'splitgenesis' && uri.host == 'join') ||
        (uri.pathSegments.length > 1 && uri.pathSegments.first == 'join');
    if (!isInvite || uri.pathSegments.isEmpty) return null;
    return normalize(uri.pathSegments.last, length);
  }
}
