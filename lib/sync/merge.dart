import '../domain/models.dart';

/// Values that only make sense together. Two people changing the amount and
/// the split of one expense must not end up with a mixture of both.
const _units = <EntryType, List<Set<String>>>{
  EntryType.expense: [
    {
      'amount',
      'currency',
      'rate',
      'payers',
      'mode',
      'inputs',
      'shares',
      'refund',
    },
  ],
  EntryType.payment: [
    {'from', 'to', 'amount', 'currency', 'rate'},
  ],
  EntryType.recurring: [
    {'template'},
    {'unit', 'every', 'start'},
  ],
};

class MergeResult {
  const MergeResult({
    required this.payload,
    required this.deleted,
    required this.needsPush,
    required this.mineLost,
  });

  final Json payload;
  final bool deleted;

  /// The result differs from what the server has.
  final bool needsPush;

  /// Something entered on this device is not part of the result. It has to stay
  /// visible to the user.
  final bool mineLost;
}

/// Three-way merge of a local change with a change that reached the server
/// first. [base] is the last state both sides knew, null if there was none.
///
/// Rules: deleting wins over editing. Changes to different fields are combined.
/// If both changed the same field, or both changed the money part, the server
/// version stays and the own version is reported as lost.
MergeResult mergeEntry({
  required EntryType type,
  required Json? base,
  required Json mine,
  required bool mineDeleted,
  required Json theirs,
  required bool theirsDeleted,
}) {
  if (theirsDeleted) {
    return MergeResult(
      payload: theirs,
      deleted: true,
      needsPush: false,
      mineLost: !mineDeleted,
    );
  }
  if (mineDeleted) {
    return MergeResult(
      payload: theirs,
      deleted: true,
      needsPush: true,
      mineLost: false,
    );
  }

  final result = Json.of(theirs);
  var needsPush = false;
  var mineLost = false;
  final keys = {...?base?.keys, ...mine.keys, ...theirs.keys};
  final units = [...?_units[type]];
  final grouped = {for (final u in units) ...u};
  units.addAll([
    for (final key in keys)
      if (!grouped.contains(key)) {key},
  ]);

  for (final unit in units) {
    bool same(Json a, Json b) => unit.every((k) => jsonEquals(a[k], b[k]));
    if (same(mine, theirs)) continue;
    if (base != null && same(mine, base)) continue;
    if (base != null && same(theirs, base)) {
      for (final key in unit) {
        if (mine.containsKey(key)) {
          result[key] = mine[key];
        } else {
          result.remove(key);
        }
      }
      needsPush = true;
    } else {
      mineLost = true;
    }
  }
  return MergeResult(
    payload: result,
    deleted: false,
    needsPush: needsPush,
    mineLost: mineLost,
  );
}

/// Structural equality. The order of keys does not matter, because the server
/// stores documents as `jsonb`.
bool jsonEquals(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return {...a.keys, ...b.keys}.every((k) => jsonEquals(a[k], b[k]));
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!jsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
