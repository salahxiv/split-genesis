/// Splits an integer amount without losing or inventing a single minor unit.
library;

/// Largest amount the app accepts, in minor units. Ten thousand such amounts
/// still fit into a 64-bit integer, so sums cannot overflow.
const int maxAmountMinor = 999999999999;

/// Distributes [total] in proportion to [weights] (largest remainder method).
///
/// The result always adds up to exactly [total]. Units left over after rounding
/// down go to the largest remainders. Equal remainders are ordered by a hash of
/// [seed] and the key: the outcome is the same on every device, but over many
/// expenses the extra cent does not always hit the same person.
Map<String, int> allocate({
  required int total,
  required Map<String, int> weights,
  required String seed,
}) {
  if (weights.isEmpty) throw ArgumentError('weights must not be empty');
  if (weights.values.any((w) => w < 0)) {
    throw ArgumentError('weights must not be negative');
  }
  final sum = weights.values.fold(BigInt.zero, (a, w) => a + BigInt.from(w));
  if (sum == BigInt.zero) throw ArgumentError('weights must not all be zero');

  final sign = total < 0 ? -1 : 1;
  final amount = BigInt.from(total.abs());
  final result = <String, int>{};
  final remainders = <String, BigInt>{};
  var assigned = 0;
  for (final MapEntry(:key, :value) in weights.entries) {
    final product = amount * BigInt.from(value);
    final floor = (product ~/ sum).toInt();
    result[key] = floor;
    remainders[key] = product.remainder(sum);
    assigned += floor;
  }

  final order =
      weights.keys.toList()..sort((a, b) {
        final byRemainder = remainders[b]!.compareTo(remainders[a]!);
        if (byRemainder != 0) return byRemainder;
        final byHash = _hash('$seed:$a').compareTo(_hash('$seed:$b'));
        return byHash != 0 ? byHash : a.compareTo(b);
      });
  for (final key in order.take(total.abs() - assigned)) {
    result[key] = result[key]! + 1;
  }
  return sign < 0 ? result.map((k, v) => MapEntry(k, -v)) : result;
}

/// 32-bit FNV-1a with the Murmur3 finaliser, because ids often differ only in
/// their last character. `String.hashCode` is not stable across platforms.
int _hash(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  hash ^= hash >> 16;
  hash = (hash * 0x85ebca6b) & 0xffffffff;
  hash ^= hash >> 13;
  hash = (hash * 0xc2b2ae35) & 0xffffffff;
  return hash ^ (hash >> 16);
}
