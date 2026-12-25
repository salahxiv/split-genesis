import 'allocation.dart';

/// How an expense is divided.
enum SplitMode {
  /// Everybody pays the same.
  equal,

  /// Each person pays an entered amount (minor units).
  exact,

  /// Percentages in basis points: 10000 is 100 %.
  percent,

  /// Weights: 2 pays twice as much as 1.
  shares;

  static SplitMode parse(String? name) =>
      values.asNameMap()[name] ?? SplitMode.equal;
}

const int fullPercent = 10000;

sealed class SplitResult {
  const SplitResult();
}

class SplitOk extends SplitResult {
  const SplitOk(this.amounts);

  /// Minor units per member. Adds up to exactly the expense amount.
  final Map<String, int> amounts;
}

/// The entered values do not add up. [missing] is positive when something is
/// left to assign and negative when too much was assigned (minor units for
/// [SplitMode.exact], basis points for [SplitMode.percent]).
class SplitMismatch extends SplitResult {
  const SplitMismatch(this.missing);

  final int missing;
}

class SplitEmpty extends SplitResult {
  const SplitEmpty();
}

/// Divides [total] according to [mode].
///
/// [inputs] holds one entry per participant: ignored for [SplitMode.equal],
/// minor units for [SplitMode.exact], basis points for [SplitMode.percent],
/// weights for [SplitMode.shares]. [seed] is the expense id.
SplitResult computeSplit({
  required SplitMode mode,
  required int total,
  required Map<String, int> inputs,
  required String seed,
}) {
  if (inputs.isEmpty || inputs.values.any((v) => v < 0)) {
    return const SplitEmpty();
  }
  switch (mode) {
    case SplitMode.equal:
      return SplitOk(
        allocate(
          total: total,
          weights: {for (final id in inputs.keys) id: 1},
          seed: seed,
        ),
      );
    case SplitMode.exact:
      final missing = total - inputs.values.fold<int>(0, (a, b) => a + b);
      if (missing != 0) return SplitMismatch(missing);
      return SplitOk(Map.of(inputs));
    case SplitMode.percent:
      final missing = fullPercent - inputs.values.fold<int>(0, (a, b) => a + b);
      if (missing != 0) return SplitMismatch(missing);
      return SplitOk(allocate(total: total, weights: inputs, seed: seed));
    case SplitMode.shares:
      if (inputs.values.every((v) => v == 0)) return const SplitEmpty();
      return SplitOk(allocate(total: total, weights: inputs, seed: seed));
  }
}
