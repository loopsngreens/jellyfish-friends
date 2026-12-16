import 'dart:convert';
import 'dart:io';

import '../study/history.dart' show stamp;
import 'balance.dart' show bays;
import 'pairs.dart' show RecordMap;

// Release inputs are pinned independently of future selection experiments.
// A new edition must not silently replace the first edition.
const edition = 'series-01';
const approvedOrder = '608ea2e7';
const approvedPool = '39e97c94';
const approvedPairs = '6f40d4fe';

typedef Publication = ({String source, List<RecordMap> index});

Publication freezeCatalog(
  List<RecordMap> pool,
  List<RecordMap> pairs,
  Map<String, List<String>> order,
) {
  if (stamp(order) != approvedOrder ||
      stamp(pool) != approvedPool ||
      stamp(pairs) != approvedPairs) {
    throw StateError('Selection differs from the approved edition');
  }
  final records = <String, RecordMap>{for (final row in pool) row['id']: row};
  final pairByCandidate = <String, RecordMap>{
    for (final pair in pairs)
      for (final id in pair['ids']) id: pair,
  };
  final source = StringBuffer()
    ..writeln(
      '// Generated release data. Keep published IDs and grids together.',
    )
    ..writeln("const seriesVersion = '$edition';")
    ..writeln('const seriesGrids = <String, Map<String, String>>{');
  final ids = <String>{};
  final index = <RecordMap>[];
  for (final bay in bays) {
    final members = order[bay]!;
    if (members.length != 50) throw StateError('Invalid bay size');
    source.writeln("  '$bay': {");
    for (final (position, candidate) in members.indexed) {
      final record = records[candidate]!;
      final grid = record['board'] as String;
      if (!RegExp(r'^[.1-8]+(/[.1-8]+)*$').hasMatch(grid)) {
        throw StateError('Invalid grid encoding');
      }
      // Generate the ID once. The app reads it literally from the snapshot.
      final id = 'jf-${stamp(['5x50', grid]).padLeft(8, '0')}';
      if (!ids.add(id)) throw StateError('Duplicate grid or ID collision');
      final entry = "    '$id': '$grid',";
      // Match dart format: wrap only if the grid fits on its own line.
      final value = "        '$grid',";
      source.writeln(
        entry.length > 80 && value.length <= 80 ? "    '$id':\n$value" : entry,
      );
      final pair = pairByCandidate[candidate]!;
      index.add({
        'catalog': edition,
        'id': id,
        'number': index.length + 1,
        'bay': bay,
        'position': position + 1,
        'fingerprint': stamp(grid),
        'candidate': candidate,
        'pair': pair['ids'],
        'axis': pair['axis'],
      });
    }
    source.writeln('  },');
  }
  source.writeln('};');
  return (source: source.toString(), index: index);
}

// Standalone regeneration from the approved offline inputs. Never write
// into the frozen catalog, including when the input files have changed.
void main() {
  dynamic read(String path) =>
      jsonDecode(File('build/$path').readAsStringSync());
  final order = read('order-01/order.json') as RecordMap;
  final editionData = freezeCatalog(
    (read('pool-01/candidates.json') as List).cast<RecordMap>(),
    (read('pairs-01/pairs.json') as List).cast<RecordMap>(),
    {
      for (final entry in order.entries)
        entry.key: (entry.value as List).cast<String>(),
    },
  );
  final dir = Directory('build/$edition')..createSync(recursive: true);
  File('${dir.path}/series_01.dart').writeAsStringSync(editionData.source);
  File('${dir.path}/index.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(editionData.index),
  );
}
