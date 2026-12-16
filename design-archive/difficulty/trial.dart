import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jellyfish_friends/game_icon.dart';
import 'package:jellyfish_friends/glass_icon_button.dart';
import 'package:jellyfish_friends/ocean_board.dart';
import 'package:jellyfish_friends/puzzle.dart';
import 'package:jellyfish_friends/rules_sheet.dart';

import 'boards.dart';
import 'rating_guide.dart';

class Trial extends StatefulWidget {
  const Trial({super.key, required this.trio, this.saved, required this.save});

  final bool trio;
  final String? saved;
  final ValueChanged<String> save;

  @override
  State<Trial> createState() => _TrialState();
}

class _TrialState extends State<Trial> {
  late final boards = widget.trio ? trioBoards : sampleBoards;
  late final games = [
    for (final (i, board) in boards.indexed) Game(parseBoard(board, i + 1)),
  ];
  late final ratings = List<int?>.filled(boards.length, null);
  int index = 0;
  int? selected;
  bool saved = true;
  Game get game => games[index];
  String get name => widget.trio ? 'Три задачи' : 'Подборка';

  @override
  void initState() {
    super.initState();
    if (widget.saved == null) return;
    try {
      final data = jsonDecode(widget.saved!);
      final current = data['index'];
      if (current is int && current >= 0 && current < boards.length)
        index = current;
      for (final (i, board) in boards.indexed) {
        final entry = data[board];
        if (entry is! Map) continue;
        games[i] = Game.restore(games[i].puzzle, entry['actions']) ?? games[i];
        final score = entry['score'];
        if (score is int && score >= 1 && score <= 5) ratings[i] = score;
      }
    } catch (_) {
      saved = false;
    }
  }

  void update(VoidCallback change) {
    setState(() {
      selected = null;
      change();
      try {
        widget.save(
          jsonEncode({
            'index': index,
            for (final (i, board) in boards.indexed)
              board: {'actions': games[i].savedActions, 'score': ratings[i]},
          }),
        );
        saved = true;
      } catch (_) {
        saved = false;
      }
    });
  }

  void tap(int i) {
    final from = selected;
    if (game.won) return;
    if (from != null && game.canConnect(from, i) == BridgeResult.allowed) {
      update(() => game.connect(from, i));
    } else {
      setState(() {
        if (from == i) {
          selected = null;
        } else if (game.freeTentacles(i) > 0) {
          selected = i;
        }
      });
    }
  }

  void go(int i) => update(() => index = i);

  String get report => [
    'Jellyfish Friends · $name · 1 — легко, 5 — трудно',
    for (final (i, g) in games.indexed)
      '${i + 1}. ${ratings[i] ?? "—"} · ${g.hasWon
          ? "решена"
          : g.canUndo
          ? "начата"
          : "не решена"}',
  ].join('\n');

  Future<void> results() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Мои оценки'),
        scrollable: true,
        content: SelectableText(report),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Закрыть'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await Clipboard.setData(ClipboardData(text: report));
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Оценки скопированы')),
                  );
              } catch (_) {
                if (ctx.mounted)
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('Выдели текст и скопируй вручную.'),
                    ),
                  );
              }
            },
            child: const Text('Скопировать'),
          ),
        ],
      ),
    );
  }

  Future<void> choose() async {
    final next = await showDialog<int>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(name, style: Theme.of(ctx).textTheme.headlineSmall),
                Text(
                  'Решено ${games.where((g) => g.hasWon).length} из ${games.length}',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (i, g) in games.indexed)
                      SizedBox(
                        width: 54,
                        height: 52,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            side: BorderSide(
                              color: i == index
                                  ? const Color(0xff18736c)
                                  : const Color(0xffb7ccc9),
                              width: i == index ? 2 : 1,
                            ),
                            backgroundColor: g.hasWon
                                ? const Color(0xffb9ebd6)
                                : Colors.white,
                          ),
                          onPressed: () => Navigator.pop(ctx, i),
                          child: Text(
                            '${i + 1}${g.hasWon
                                ? " ✓"
                                : g.canUndo
                                ? " ·"
                                : ""}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.tonal(
                  onPressed: () => Navigator.pop(ctx, -1),
                  child: const Text('Мои оценки'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('К задаче'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || next == null) return;
    if (next < 0) {
      await results();
    } else {
      go(next);
    }
  }

  Future<void> rate() async {
    final last = index == boards.length - 1;
    final advance = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 16,
          ),
          backgroundColor: const Color(0xfff7fffb),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Задача ${index + 1}',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Насколько сложно?',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                  const RatingGuideButton(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (var n = 1; n <= 5; n++)
                        SizedBox.square(
                          dimension: 44,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              padding: EdgeInsets.zero,
                              backgroundColor: ratings[index] == n
                                  ? const Color(0xff14695f)
                                  : const Color(0xffd9eee9),
                              foregroundColor: ratings[index] == n
                                  ? Colors.white
                                  : const Color(0xff154844),
                            ),
                            onPressed: () {
                              update(
                                () => ratings[index] = ratings[index] == n
                                    ? null
                                    : n,
                              );
                              refresh(() {});
                            },
                            child: Text(
                              '$n',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 8, 12, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [Text('Легко'), Text('Трудно')],
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(last ? 'Мои оценки' : 'Дальше'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('К задаче'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || advance != true) return;
    if (last) {
      await results();
    } else {
      go(index + 1);
    }
  }

  Widget icon(GameSymbol symbol, String label, VoidCallback? action) =>
      GlassIconButton(label: label, icon: GameIcon(symbol), onPressed: action);

  @override
  Widget build(BuildContext context) {
    final won = game.won;
    final separated =
        !won && game.completeJellyfish == game.puzzle.jellyfish.length;
    final last = index == games.length - 1;
    final score = ratings[index];
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xffd8f3ee),
          image: DecorationImage(
            image: AssetImage(
              'assets/design/pack-backgrounds/sandy-cove-02.webp',
            ),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(6, 10, 6, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      icon(GameSymbol.levels, 'Все задачи', choose),
                      Flexible(
                        child: FilledButton.tonal(
                          onPressed: choose,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Задача ${index + 1} из ${boards.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                      icon(
                        GameSymbol.rules,
                        'Правила',
                        () => showRulesSheet(context),
                      ),
                    ],
                  ),
                  Expanded(
                    child: IgnorePointer(
                      ignoring: won,
                      child: OceanBoard(
                        key: ObjectKey(game),
                        game: game,
                        backdrop: OceanBackdrop.sunnyCove,
                        framed: false,
                        selected: selected,
                        onJellyfish: tap,
                        onBridge: (pair) => update(() => game.remove(pair)),
                        onBackground: () => setState(() => selected = null),
                      ),
                    ),
                  ),
                  if (!saved || separated || won)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 14,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .93),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        !saved
                            ? 'Сохранение недоступно'
                            : separated
                            ? 'Соедини все группы в одну компанию.'
                            : 'Все медузы вместе!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 7,
                      horizontal: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xf2f6fffa),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        icon(
                          GameSymbol.undo,
                          'Отменить ход',
                          game.canUndo ? () => update(game.undo) : null,
                        ),
                        icon(
                          GameSymbol.restart,
                          'Начать заново',
                          game.bridges.isEmpty
                              ? null
                              : () => update(game.reset),
                        ),
                        Flexible(
                          flex: 6,
                          child: FilledButton(
                            onPressed: rate,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                score == null ? 'Оценить' : 'Оценка $score',
                              ),
                            ),
                          ),
                        ),
                        Flexible(
                          flex: 5,
                          child: TextButton(
                            onPressed: last ? results : () => go(index + 1),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                last
                                    ? 'Итоги'
                                    : won
                                    ? 'Дальше'
                                    : 'Пропуск',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
