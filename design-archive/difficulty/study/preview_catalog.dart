import '../questions.dart';
import 'history.dart';

final previewCatalog = HistoryCatalog(
  header: const {
    'format': 3,
    'study': '5x50',
    'catalog': 'form-preview',
    'build': 'preview-1',
    'form': 3,
    'rules': 'classic-1',
    'questions': questionVersion,
  },
  grids: const {
    'empty': '1.2.1',
    'single': '2.3.1',
    'pair': '1.2.2.1',
    'triple': '2.3.2.1',
  },
  metadata: (_) => const {},
  invitation: (log) {
    final a = log.current;
    final id = log.source.keys[a.board];
    final codes = questionsFor(
      first: a.number == 1,
      planned: switch (id) {
        'single' => ['click-1'],
        'pair' => ['joy-1', 'ahead-1'],
        'triple' => ['whole-1', 'start-1', 'length-1'],
        _ => [],
      },
      separate: false,
      reset: a.resetSeq != null,
      won: a.game.won,
      reviewed: a.reviewed,
      asked: a.asked,
    );
    return [
      for (final code in codes)
        (
          code: code,
          basis: code == 'reset-1'
              ? log.events[a.resetSeq! - 1]['id'] as String
              : id,
          options: prompts[code]!.options.length,
        ),
    ];
  },
);
