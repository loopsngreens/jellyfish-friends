import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ocean_board.dart';
import 'puzzle.dart';

final _puzzle = Puzzle('Первые щупальца', const [
  Jellyfish(1, 1, 2),
  Jellyfish(5, 1, 2),
  Jellyfish(1, 4, 2),
  Jellyfish(5, 4, 2),
]);

enum _Action { connect, remove, undo }

const _top = (from: 0, to: 1);
const _bottom = (from: 2, to: 3);
const _steps = [
  (
    action: _Action.connect,
    bridge: _top,
    title: 'Соедини двух медуз',
    hint: 'Число 2 означает две связи. Нажми на подсвеченную медузу, затем на её соседку справа.',
  ),
  (
    action: _Action.connect,
    bridge: _top,
    title: 'Добавь вторую связь',
    hint: 'У верхней пары осталось по одному свободному щупальцу. Соедини их ещё раз.',
  ),
  (
    action: _Action.remove,
    bridge: _top,
    title: 'Убери одно соединение',
    hint: 'У пары может быть до двух связей. Нажми на двойную связь, чтобы убрать одну.',
  ),
  (
    action: _Action.undo,
    bridge: null,
    title: 'Верни ход',
    hint: 'Нажми «Отменить», чтобы восстановить вторую линию.',
  ),
  (
    action: _Action.connect,
    bridge: _bottom,
    title: 'Соедини нижнюю пару',
    hint: 'Нажми на подсвеченную медузу, затем на её соседку справа.',
  ),
  (
    action: _Action.connect,
    bridge: _bottom,
    title: 'Добавь нижней паре вторую связь',
    hint: 'Посмотри, что произойдёт, когда все щупальца будут заняты.',
  ),
];

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, required this.firstPlay});

  final bool firstPlay;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final _game = Game(_puzzle);
  int _stepIndex = 0;
  int? _selected;
  String? _feedback;

  ({_Action action, Bridge? bridge, String title, String hint})? get _step =>
      _stepIndex < _steps.length ? _steps[_stepIndex] : null;

  int? get _highlighted {
    final step = _step;
    if (step?.action != _Action.connect) return null;
    final bridge = step!.bridge!;
    return _selected == bridge.from ? bridge.to : bridge.from;
  }

  void _clearSelection() {
    _selected = null;
    _feedback = null;
  }

  void _advance() {
    if (_step != null) _stepIndex++;
    _clearSelection();
  }

  void _tapJellyfish(int index) {
    setState(() {
      final step = _step;
      final from = _selected;
      _feedback = null;
      if (step?.action == _Action.remove || step?.action == _Action.undo) {
        return;
      }
      if (from == index) {
        _clearSelection();
        return;
      }
      if (from == null) {
        if (_game.freeTentacles(index) > 0) {
          _selected = index;
        } else {
          _feedback = 'Все щупальца этой медузы заняты. Нажми на связь, чтобы снять одну линию.';
        }
        return;
      }

      final result = _game.canConnect(from, index);
      if (result != BridgeResult.allowed) {
        _feedback = switch (result) {
          BridgeResult.notNeighbors =>
            'По диагонали нельзя. Выбери соседку в том же ряду или столбце.',
          BridgeResult.doubleBridge => 'У этой пары уже две связи.',
          BridgeResult.noFreeTentacle =>
            'У этой соседки нет свободных щупалец.',
          BridgeResult.crossesBridge => 'Щупальца не пересекаются.',
          BridgeResult.allowed => null,
        };
        return;
      }
      if (step != null && step.bridge != bridgeBetween(from, index)) {
        _clearSelection();
        return;
      }
      _game.connect(from, index);
      _advance();
    });
  }

  void _remove(Bridge bridge) {
    final step = _step;
    if (step != null &&
        (step.action != _Action.remove || step.bridge != bridge)) {
      return;
    }
    setState(() {
      _game.remove(bridge);
      _advance();
    });
  }

  void _undo() {
    setState(() {
      _game.undo();
      _advance();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final step = _step;
    final won = _game.won;
    final ready = _game.completeJellyfish;
    final separated = ready == _puzzle.jellyfish.length && !won;
    final title = won
        ? 'Компания собрана!'
        : separated
        ? 'Получились две компании'
        : step?.title ?? 'Собери всех вместе';
    final hint =
        _feedback ??
        (won
            ? 'Все щупальца заняты, и от любой медузы можно добраться до любой другой.'
            : separated
            ? 'Убери по одной связи сверху и снизу, затем соедини свободные щупальца по вертикали.'
            : step?.hint ??
                  'Соедини группы по вертикали. Если щупалец не хватает, сними лишнюю связь.');

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            setState(_clearSelection),
      },
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topLeft,
              radius: 1.12,
              colors: [Color(0xff1b4957), Color(0xff091e30)],
            ),
          ),
          child: SizedBox.expand(
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 416),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            _puzzle.title,
                            style: const TextStyle(
                              fontSize: 29,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 104),
                          child: Semantics(
                            liveRegion: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  hint,
                                  style: const TextStyle(fontSize: 15),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ),
                          ),
                        ),
                        OceanBoard(
                          game: _game,
                          backdrop: OceanBackdrop.coralBay,
                          faces: const [
                            JellyFace.girl,
                            JellyFace.boy,
                            JellyFace.boy,
                            JellyFace.girl,
                          ],
                          selected: _selected,
                          highlighted: _highlighted,
                          onJellyfish: _tapJellyfish,
                          onBridge: _remove,
                          onBackground: () => setState(_clearSelection),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '$ready из 4 медуз готовы',
                          style: const TextStyle(color: Color(0xffbfdae8)),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            OutlinedButton(
                              onPressed:
                                  _game.canUndo &&
                                      (step == null ||
                                          step.action == _Action.undo)
                                  ? _undo
                                  : null,
                              child: const Text('Отменить'),
                            ),
                            if (won)
                              FilledButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(true),
                                child: Text(
                                  widget.firstPlay ? 'К Тихой бухте' : 'Готово',
                                ),
                              )
                            else
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(true),
                                child: const Text('Пропустить'),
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
      ),
    );
  }
}
