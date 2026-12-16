// Run explicitly with flutter test --no-pub --dart-define=SERIES_WEB=true.
// Pass private paths through the process environment, never via dart-define.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart' hide same;

import '../../../test/puzzle_test.dart' show samePuzzle;
import '../questions.dart' show prompts;
import '../study/history.dart' show interests, same;
import '../study/verify_series.dart' show readExport;
import 'balance.dart';
import 'catalog.dart';
import 'folds.dart';
import 'order.dart';
import 'pairs.dart';
import 'pool.dart';
import 'protocol.dart';

void require(bool ok, String message) {
  if (!ok) throw StateError(message);
}

void main() {
  test('Закрытая серия. Сначала сверка всех прогнозов, затем метрики', () {
    final env = Platform.environment;
    final folder = Directory(env['JF_OUTPUT']!).resolveSymbolicLinksSync();
    final root = Directory.current.resolveSymbolicLinksSync();
    require(
      !('${folder.toLowerCase()}${Platform.pathSeparator}').startsWith(
        '${root.toLowerCase()}${Platform.pathSeparator}',
      ),
      'Output must be outside the project',
    );
    final predictions = File('$folder/predictions.json');
    final report = File('$folder/metrics.json');
    require(!report.existsSync(), 'Use an empty output folder');
    final pool = generatePool(Screening(samePuzzle));
    final pairs = matchPool(pool).pairs;
    final draft = balance(pool, pairs, samePuzzle).draft;
    final index = freezeCatalog(
      pool,
      pairs,
      arrange(pool, draft, samePuzzle).order,
    ).index;
    final plan = design(pool, pairs, index, samePuzzle);
    require(plan.families == 112, 'Unexpected families');
    final history = readExport(env['JF_EXPORT']!);
    final scores = firstWinScores(history);
    require(
      scores.length == 250 && history.attempts.length == 250,
      'Expected one completed and rated first attempt per board',
    );
    // Validate the separate follow-up without using it as a model input.
    final extra = jsonDecode(File(env['JF_INTEREST']!).readAsStringSync());
    final rows = extra['rows'] as List;
    require(
      extra['catalog'] == edition &&
          same(extra['labels'], interests) &&
          rows.length == 250,
      'Unexpected supplement',
    );
    final byNumber = {for (final r in rows) r['number']: r};
    var added = 0;
    for (final a in history.attempts) {
      final row = byNumber[a.board + 1];
      final saved = history
          .eventsFor(a)
          .where((e) => e['kind'] == 'feedback' && e['won'] == true)
          .last;
      final int? original = saved['args'][1];
      if (original == null) added++;
      require(
        row['board'] == history.source.keys[a.board] &&
            row['interest'] is int &&
            {0, 1, 2}.contains(row['interest']) &&
            (original == null
                ? row['source'] == 'author-followup'
                : row['source'] == 'first-win-feedback' &&
                      row['interest'] == original),
        'Supplement mismatch',
      );
    }
    require(added == 3, 'Unexpected supplement coverage');
    final saved = Forecast.train(plan, scores).save(predictions);
    final data = jsonDecode(predictions.readAsStringSync());
    final entries = data['predictions'] as List;
    require(
      entries.length == 250 &&
          data['method'] == method &&
          data['catalog'] == edition &&
          data['split'] == splitStamp &&
          data['features'] == featureStamp,
      'Incomplete forecast',
    );
    final expected = {for (final f in plan.fields) f.id: f.fold + 1};
    for (final row in entries) {
      require(
        expected.remove(row['id']) == row['round'] &&
            row['train'] == 200 &&
            row.length == 6 &&
            [
              'model',
              'median',
              'mode',
            ].every((key) => row[key] is int && row[key] >= 1 && row[key] <= 5),
        'Invalid forecast row',
      );
    }
    require(expected.isEmpty, 'Missing boards');
    print('Verified 250 IDs, 5 rounds, 3 predictions per ID. Scoring now.');
    final results = saved.evaluate();
    final payload = jsonEncode({
      'rounds': results,
      'questions': {
        for (final p in prompts.entries) p.key: [p.value.text, p.value.options],
      },
    });
    report.createSync(exclusive: true);
    report.writeAsStringSync(payload, flush: true);
    require(report.readAsStringSync() == payload, 'Incomplete metrics');
    print(jsonEncode(results));
  });
}
