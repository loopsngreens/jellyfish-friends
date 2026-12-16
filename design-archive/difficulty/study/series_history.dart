import '../questions.dart';
import 'question_codes.dart';
import '../series.dart';
import 'history.dart';

// Offline verification profile. The pilot entry point never imports this file.
final legacySeriesHistoryCatalog = HistoryCatalog(
  header: const {
    'format': 2,
    'study': '5x50',
    'catalog': seriesVersion,
    'build': 'series-local-1',
    'rules': 'classic-1',
    'form': 2,
  },
  grids: Map.unmodifiable({for (final b in series) b.id: b.grid}),
  metadata: (id) {
    final b = seriesById[id]!;
    return {'bay': b.bay, 'position': b.position};
  },
  zoomFrom: 0,
);

final seriesHistoryCatalog = HistoryCatalog(
  header: Map.unmodifiable({
    ...legacySeriesHistoryCatalog.header,
    'format': 3,
    'form': 3,
    'build': const bool.fromEnvironment('SERIES_WEB')
        ? 'series-web-1'
        : 'series-local-2',
    'questions': questionVersion,
  }),
  grids: legacySeriesHistoryCatalog.grids,
  metadata: legacySeriesHistoryCatalog.metadata,
  zoomFrom: 0,
  invitation: (log) => invitationFor(log, questionCodes),
);

List<QuestionCue> invitationFor(History log, Map<String, String> codes) {
  final a = log.current;
  final board = log.source.keys[a.board];
  final separate = log
      .eventsFor(a)
      .where((e) => e['outcome'] == 'separate')
      .firstOrNull;
  final reset = a.resetSeq;
  final chosen = questionsFor(
    first: a.number == 1,
    planned: [?codes[board]],
    separate: separate != null,
    reset: reset != null,
    won: a.game.won,
    reviewed: a.reviewed,
    asked: a.asked,
  );
  return [
    for (final code in chosen)
      (
        code: code,
        options: prompts[code]!.options.length,
        basis: switch (code) {
          'reset-1' => log.events[reset! - 1]['id'] as String,
          'repair-1' => separate!['id'] as String,
          _ => board,
        },
      ),
  ];
}
