import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brush_icon.dart';
import 'button_feedback.dart';
import 'lagoon_button.dart';
import 'ocean_board.dart';
import 'puzzle.dart';
import 'rules_sheet.dart';

final _lessons = [
  Puzzle('Познакомь медуз', const [Jellyfish(0, 0, 1), Jellyfish(1, 0, 1)]),
  Puzzle('Сколько ещё нужно?', const [
    Jellyfish(0, 0, 1),
    Jellyfish(1, 0, 3),
    Jellyfish(1, 1, 2),
  ]),
  Puzzle('Две компании', const [
    Jellyfish(0, 0, 2),
    Jellyfish(1, 0, 2),
    Jellyfish(0, 1, 1),
    Jellyfish(1, 1, 1),
  ]),
];

class TutorialLesson extends StatefulWidget {
  const TutorialLesson({
    super.key,
    this.onDone,
    this.doneLabel = 'Пройти ещё раз',
  });

  final VoidCallback? onDone;
  final String doneLabel;

  @override
  State<TutorialLesson> createState() => _TutorialLessonState();
}

class _TutorialLessonState extends State<TutorialLesson> {
  int _lesson = 0;
  int _moves = 0;
  int _hintLevel = 0;
  int? _selected;
  String? _feedback;
  bool _explainedUndo = false;
  late Game _game = _startPosition();

  Game _startPosition() {
    final game = Game(_lessons[_lesson]);
    if (_lesson == 2) {
      game.connect(0, 1);
      game.connect(0, 1);
      game.connect(2, 3);
    }
    return game;
  }

  void _clearFeedback() {
    _selected = null;
    _feedback = null;
    _hintLevel = 0;
  }

  void _restartLesson() {
    _game = _startPosition();
    _moves = 0;
    _clearFeedback();
  }

  void _tapJellyfish(int index) {
    setState(() {
      final from = _selected;
      if (from == index) {
        _clearFeedback();
        return;
      }
      if (from == null) {
        if (_game.freeTentacles(index) > 0) {
          _selected = index;
          _feedback = null;
        } else {
          _feedback = 'У этой медузы заняты все щупальца. Нажми на связь, чтобы снять линию.';
        }
        return;
      }
      final result = _game.connect(from, index);
      if (result == BridgeResult.allowed) {
        _moves++;
        _clearFeedback();
        return;
      }
      if (_game.freeTentacles(index) > 0) _selected = index;
      _feedback = switch (result) {
        BridgeResult.notNeighbors =>
          'Связать можно ближайших медуз в одном ряду или столбце.',
        BridgeResult.doubleBridge => 'У этой пары уже две связи.',
        BridgeResult.noFreeTentacle => 'У этой медузы нет свободных щупалец.',
        BridgeResult.crossesBridge => 'На пути уже есть связь.',
        BridgeResult.allowed => null,
      };
    });
  }

  void _remove(Bridge bridge) {
    setState(() {
      _game.remove(bridge);
      _moves++;
      _clearFeedback();
      if (!_explainedUndo) {
        _explainedUndo = true;
        _feedback = 'Линия снята. Ракушка со стрелкой отменяет последний ход.';
      }
    });
  }

  void _undo() {
    setState(() {
      _game.undo();
      _moves--;
      _clearFeedback();
    });
  }

  void _requestHint() {
    setState(() {
      _feedback = null;
      _hintLevel = (_hintLevel + 1) % 3;
    });
  }

  String get _hint {
    final detailed = _hintLevel == 2;
    switch (_lesson) {
      case 0:
        final selected = _selected != null;
        if (detailed) {
          return selected
              ? 'Нажми на соседку с пузырьками.'
              : 'Нажми на любую медузу, затем на соседку.';
        }
        return selected
            ? 'Пузырьки показывают, с кем можно соединить выбранную медузу.'
            : 'Начни с нажатия на медузу.';
      case 1:
        if (!detailed) {
          final left = _game.freeTentacles(1);
          return 'Число на жемчужине — сколько связей нужно медузе. '
              'У тройки свободно $left из 3 щупалец.';
        }
        if (_game.bridges[bridgeBetween(1, 2)] == 1) {
          return 'Соедини тройку и двойку ещё раз, чтобы добавить вторую линию.';
        }
        return _game.freeTentacles(2) == 0
            ? 'Соедини тройку с единицей слева.'
            : 'Соедини тройку с единицей одной линией, а с двойкой — двумя.';
      default:
        final top = _game.bridges[bridgeBetween(0, 1)] ?? 0;
        final bottom = _game.bridges[bridgeBetween(2, 3)] ?? 0;
        if (top == 2 || bottom == 1) {
          if (!detailed) {
            return 'Чтобы соединить две компании, освободи щупальца. '
                'Нажатие на связь убирает одну линию.';
          }
          if (top == 2 && bottom == 1) {
            return 'Убери по одной линии у верхней пары и у нижней пары.';
          }
          return top == 2
              ? 'Убери одну из двух линий у верхней пары.'
              : 'Убери горизонтальную линию у нижней пары.';
        }
        if (_game.freeTentacles(2) != 0 || _game.freeTentacles(3) != 0) {
          return detailed
              ? 'Соедини верхнюю и нижнюю медуз в каждом столбце без связи.'
              : 'Посмотри, какие соседки в разных рядах освободили щупальца.';
        }
        return 'Соедини двух верхних медуз одной линией.';
    }
  }

  String get _goal => switch (_lesson) {
    0 => 'Соедини этих двух медуз.',
    1 => 'Собери всех троих в одну компанию.',
    _ => 'Собери всех медуз в одну компанию.',
  };

  void _advance() {
    if (_lesson == _lessons.length - 1) {
      if (widget.onDone case final onDone?) {
        onDone();
      } else {
        setState(() {
          _lesson = 0;
          _explainedUndo = false;
          _restartLesson();
        });
      }
      return;
    }
    setState(() {
      _lesson++;
      _restartLesson();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final won = _game.won;
    final message = won
        ? 'Вся компания в сборе!'
        : _feedback ?? (_hintLevel == 0 ? null : _hint);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            setState(_clearFeedback),
      },
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topLeft,
              radius: 1.2,
              colors: [Color(0xfff3f7de), Color(0xffc3eae3)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Обучение',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: colors.primary,
                              ),
                            ),
                          ),
                          ButtonFeedback(
                            builder: (states) => TextButton.icon(
                              statesController: states,
                              onPressed: () => showRulesSheet(context),
                              icon: BrushIcon(
                                'rules',
                                size: 19,
                                color: colors.primary,
                              ),
                              label: const Text('Правила'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Semantics(
                        header: true,
                        child: Text(_game.puzzle.title, style: _heading(theme)),
                      ),
                      const SizedBox(height: 4),
                      Text(_goal, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 12),
                      OceanBoard(
                        key: ValueKey(_game),
                        game: _game,
                        backdrop: OceanBackdrop.sunnyCove,
                        selected: _selected,
                        onJellyfish: _tapJellyfish,
                        onBridge: _remove,
                        onBackground: () => setState(_clearFeedback),
                      ),
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              message ?? '',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          ButtonFeedback(
                            builder: (states) => IconButton(
                              statesController: states,
                              onPressed: _moves == 0 ? null : _undo,
                              icon: Semantics(
                                label: 'Отменить ход',
                                child: Opacity(
                                  opacity: _moves == 0 ? .45 : 1,
                                  child: Image.asset(
                                    'assets/controls/nautilus-undo.webp',
                                    width: 39,
                                    height: 39,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: won
                                  ? LagoonButton(
                                      onPressed: _advance,
                                      glass: true,
                                      compact: true,
                                      label: _lesson == _lessons.length - 1
                                          ? widget.doneLabel
                                          : 'Дальше',
                                    )
                                  : LagoonButton(
                                      onPressed: _requestHint,
                                      glass: true,
                                      compact: true,
                                      label: switch (_hintLevel) {
                                        1 => 'Ещё подсказка',
                                        2 => 'Скрыть подсказку',
                                        _ => 'Подсказка',
                                      },
                                    ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          SizedBox(
                            width: 124,
                            child: LagoonButton(
                              onPressed: () => setState(_restartLesson),
                              label: 'Заново',
                              compact: true,
                            ),
                          ),
                          if (widget.onDone case final onDone?)
                            if (!won || _lesson < _lessons.length - 1)
                              SizedBox(
                                width: 132,
                                child: LagoonButton(
                                  onPressed: onDone,
                                  label: 'Пропустить',
                                  compact: true,
                                ),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle? _heading(ThemeData theme) =>
    theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900);
