import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/features/sharing/invite_code.dart';

void main() {
  const code = 'ABCD0EFGH1JK';

  test('finds the code however it arrives', () {
    for (final text in [
      code,
      'abcd-oefg-hijk',
      ' ABCD 0EFG H1JK ',
      InviteCode.link(code),
      'Join “Rome” in Split Genesis: splitgenesis://join/$code\n\n'
          'Or enter this code: ABCD-0EFG-H1JK',
      'Komm in die Gruppe. Code: abcd-0efg-hljk.',
    ]) {
      expect(InviteCode.find(text), code, reason: text);
    }
  });

  test('anything else is no code', () {
    for (final text in ['', 'ABCD', '$code$code', 'ABCD-0EFG-H1J!', 'U' * 12]) {
      expect(InviteCode.find(text), isNull, reason: text);
    }
    expect(InviteCode.normalize(code, InviteCode.recoveryLength), isNull);
  });

  test('links', () {
    String? from(String s) => InviteCode.fromUri(Uri.parse(s));
    expect(from('splitgenesis://join/$code'), code);
    expect(from('splitgenesis://join/abcd-0efg-h1jk'), code);
    expect(from('https://example.org/join/$code'), code);
    for (final other in [
      'splitgenesis://join',
      'splitgenesis://join/',
      'splitgenesis://other/$code',
      'splitgenesis://join/short',
      'https://example.org/$code',
    ]) {
      expect(from(other), isNull, reason: other);
    }
  });

  test('written in groups of four', () {
    expect(InviteCode.pretty(code), 'ABCD-0EFG-H1JK');
    expect(InviteCode.normalize(InviteCode.pretty(code), 12), code);
  });
}
