import 'dart:math';

import 'package:jellyfish_friends/puzzle.dart';

import '../study/history.dart' show stamp;
import 'balance.dart';
import 'pairs.dart';
import 'select.dart' show Draw;

const orderVersion = 'order-01';
const orderSeed = 20261220;
const pairGap = 11;
const relatedGap = 5;
const window = 5;

class _Item {
  _Item(this.field, this.pair, this.axis, this.first);
  final Profile field;
  final int pair;
  final String axis;
  final bool first;
  late final drawing = Drawing(field.data['board']);
  final related = <_Item>{};
  late final size = field.data['target'] as double;
  late final volume = volumes.indexOf(field.lines);
  late final method = field.method;
  late final grid = field.grid;
}

// Compare distributions in two five-field samples, without requiring
// identical traits at corresponding positions.
int _ends(List<_Item> head, List<_Item> tail) {
  final delta = List.filled(volumes.length + methods.length, 0);
  var lines = 0;
  var size = 0.0;
  for (var i = 0; i < window; i++) {
    final a = head[i], b = tail[tail.length - window + i];
    delta[a.volume]++;
    delta[b.volume]--;
    delta[volumes.length + a.method]++;
    delta[volumes.length + b.method]--;
    lines += a.field.lines - b.field.lines;
    size += a.size - b.size;
  }
  var volume = 0, method = 0;
  for (var i = 0; i < delta.length; i++) {
    if (i < volumes.length) {
      volume += delta[i].abs();
    } else {
      method += delta[i].abs();
    }
  }
  return max<int>(0, volume - 4) +
      max<int>(0, method - 2) +
      max<int>(0, lines.abs() - window) +
      max<int>(0, (size.abs() - 2 * window).ceil());
}

int _violations(List<_Item> current, List<_Item> prior, bool last) {
  final starts = List.filled(25, -1);
  final previous = <String, int>{};
  var cost = _ends(current, current);
  if (last) cost += _ends(prior, current);
  _Item at(int i) => i < 0 ? prior[prior.length + i] : current[i];
  for (var i = 0; i < current.length; i++) {
    final a = current[i];
    if (a.first) {
      // balance-01 already alternates the first variant. Preserve its
      // tie-break when several pairs for the same contrast start in a block.
      if ((previous[a.axis] ?? -1) > a.pair) cost++;
      previous[a.axis] = a.pair;
      starts[a.pair] = i;
    } else {
      cost += max(0, pairGap - (i - starts[a.pair]));
    }
    final before = i + prior.length;
    if (before == 0) continue;
    final b = at(i - 1);
    if (a.grid == b.grid) cost++;
    if (a.axis == b.axis) cost++;
    if (before >= 2 && a.volume == b.volume && a.volume == at(i - 2).volume)
      cost++;
    if (before >= 3 &&
        a.method == b.method &&
        a.method == at(i - 2).method &&
        a.method == at(i - 3).method)
      cost++;
    if (a.related.isNotEmpty) {
      for (var d = 1; d < relatedGap && d <= before; d++) {
        if (a.related.contains(at(i - d))) cost++;
      }
    }
  }
  return cost;
}

// Shuffle first. Repair only violations, with no incentive to sort fields by
// a difficulty score. All moves preserve the bay and block of both fields.
List<_Item> _arrange(
  List<List<_Item>> blocks,
  List<_Item> prior,
  bool last,
  Draw draw,
) {
  final swaps = [
    for (var start = 0; start < 50; start += 10)
      for (var i = start; i < start + 10; i++)
        for (var j = i + 1; j < start + 10; j++) (i, j),
  ];
  for (var restart = 0; restart < 50; restart++) {
    for (final block in blocks) draw.shuffle(block);
    final row = blocks.expand((b) => b).toList();
    void swap(int i, int j) {
      final old = row[i];
      row[i] = row[j];
      row[j] = old;
    }

    var cost = _violations(row, prior, last);
    for (var pass = 0; pass < 8 && cost > 0; pass++) {
      draw.shuffle(swaps);
      for (final (i, j) in swaps) {
        swap(i, j);
        final next = _violations(row, prior, last);
        if (next == 0) return row;
        if (next > cost) {
          swap(i, j);
        } else {
          cost = next;
        }
      }
    }
    if (cost == 0) return row;
  }
  throw StateError('No valid draft order within search limits');
}

typedef OrderDraft = ({RecordMap summary, Map<String, List<String>> order});

OrderDraft arrange(
  List<RecordMap> pool,
  List<RecordMap> draft,
  bool Function(Puzzle, Puzzle) same,
) {
  final profiles = <String, Profile>{for (final r in pool) r['id']: Profile(r)};
  final draw = Draw(orderSeed);
  final prior = <_Item>[];
  final order = <String, List<String>>{};
  final used = <String>{};
  for (final bay in bays) {
    final rows = draft.where((r) => r['bay'] == bay).toList();
    final blocks = List.generate(5, (_) => <_Item>[]);
    if (rows.length != 25) throw StateError('Invalid bay size');
    for (final (idx, r) in rows.indexed) {
      final at = (r['blocks'] as List).cast<int>();
      final ids = (r['candidates'] as List).cast<String>();
      if (at.length != 2 || ids.length != 2 || at.first >= at.last) {
        throw StateError('Invalid pair');
      }
      for (final (i, id) in ids.indexed) {
        if (!used.add(id)) throw StateError('Repeated candidate');
        blocks[at[i]].add(_Item(profiles[id]!, idx, r['axis'], i == 0));
      }
    }
    if (blocks.any((b) => b.length != 10))
      throw StateError('Invalid block size');
    final local = blocks.expand((b) => b).toList();
    final nearby = [...prior.skip(max(0, prior.length - relatedGap + 1))];
    for (final a in local) {
      for (final b in nearby) {
        if (a.drawing.closeTo(b.drawing, same)) {
          a.related.add(b);
          b.related.add(a);
        }
      }
      nearby.add(a);
    }
    final row = _arrange(blocks, prior, bay == bays.last, draw);
    order[bay] = [for (final a in row) a.field.id];
    prior.addAll(row);
  }
  return (
    order: order,
    summary: {
      'version': orderVersion,
      'seed': orderSeed,
      'balance': draftVersion,
      'draftStamp': stamp(draft),
      'bays': order.length,
      'fields': used.length,
      'pairs': draft.length,
      'orderStamp': stamp(order),
    },
  );
}
