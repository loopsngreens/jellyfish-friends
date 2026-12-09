import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'ceramic_stamp.dart';
import 'lagoon_button.dart';
import 'levels.dart';
import 'ocean_board.dart';
import 'puzzle.dart';

const _art = 'assets/level_picker/';

Future<int?> pickField(BuildContext context, {required List<Game> games}) {
  return Navigator.of(context)
      .push<int>(MaterialPageRoute(builder: (_) => _PackPicker(games: games)));
}

class _PackPicker extends StatefulWidget {
  const _PackPicker({required this.games});

  final List<Game> games;

  @override
  State<_PackPicker> createState() => _PackPickerState();
}

class _PackPickerState extends State<_PackPicker> {
  LevelPack _selection = LevelPack.sandyCove;

  Future<void> _choosePack() async {
    final navigator = Navigator.of(context);
    final pack = _selection;
    final level = await navigator.push<int>(
      MaterialPageRoute(
        builder: (_) => _FieldPicker(games: widget.games, pack: pack),
      ),
    );
    if (mounted && level != null) navigator.pop(level);
  }

  @override
  Widget build(BuildContext context) {
    return _PickerPage(
      title: 'Выбрать бухту',
      content: (height) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              child: SizedBox(
                width: 368,
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    const spacing = 14.0;
                    final side = ((bounds.maxWidth - spacing) / 2)
                        .floorToDouble();
                    return Wrap(
                      alignment: WrapAlignment.center,
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        for (final pack in LevelPack.values)
                          SizedBox.square(
                            dimension: side,
                            child: _CoveWindow(
                              pack: pack,
                              selected: pack == _selection,
                              onTap: () => setState(() => _selection = pack),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            _PickerConfirmation(label: 'Выбрать', onPressed: _choosePack),
          ],
        ),
      ),
    );
  }
}

class _CoveWindow extends StatelessWidget {
  const _CoveWindow({
    required this.pack,
    required this.selected,
    required this.onTap,
  });

  final LevelPack pack;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final range = '${pack.firstLevel + 1}–${pack.endLevel}';
    return Semantics(
      label: '${pack.title}. Уровни $range',
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: ExcludeSemantics(
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (context, bounds) {
                final width = bounds.maxWidth;
                final inset = width * .12;
                return Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      left: -4,
                      right: -4,
                      top: -4,
                      bottom: -4,
                      child: AnimatedOpacity(
                        opacity: selected ? 1 : 0,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(width * .14),
                            border: Border.all(color: const Color(0xff37786e)),
                            boxShadow: [
                              BoxShadow(
                                color: pack.backdrop.selectionGlow,
                                blurRadius: 13,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(inset),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(width * .12),
                        child: Image.asset(
                          '$_art${pack.name}-window.webp',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Image.asset('${_art}porthole-sand.webp', fit: BoxFit.fill),
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: width * .21),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: CeramicStamp(range, size: width * .26),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

enum _LevelProgress {
  closed('Не начат'),
  ajar('Начат'),
  open('Пройден');

  const _LevelProgress(this.label);

  final String label;

  static _LevelProgress of(Game game) {
    if (game.won) return open;
    return game.canUndo ? ajar : closed;
  }
}

class _FieldPicker extends StatefulWidget {
  const _FieldPicker({required this.games, required this.pack});

  final List<Game> games;
  final LevelPack pack;

  @override
  State<_FieldPicker> createState() => _FieldPickerState();
}

class _FieldPickerState extends State<_FieldPicker> {
  late int _selection = _initialLevel();

  int _initialLevel() {
    final pack = widget.pack;
    int? firstUnfinished;
    for (var level = pack.firstLevel; level < pack.endLevel; level++) {
      final progress = _LevelProgress.of(widget.games[level]);
      if (progress == _LevelProgress.ajar) return level;
      if (progress == _LevelProgress.closed) firstUnfinished ??= level;
    }
    return firstUnfinished ?? pack.firstLevel;
  }

  @override
  Widget build(BuildContext context) {
    final pack = widget.pack;
    final progress = _LevelProgress.of(widget.games[_selection]);
    return _PickerPage(
      title: pack.title,
      backdrop: pack.backdrop,
      content: (height) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              child: GridView.count(
                primary: false,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                clipBehavior: Clip.none,
                padding: EdgeInsets.zero,
                crossAxisCount: 5,
                crossAxisSpacing: 8,
                mainAxisSpacing: 18,
                mainAxisExtent: 84,
                children: [
                  for (
                    var level = pack.firstLevel;
                    level < pack.endLevel;
                    level++
                  )
                    _LevelShell(
                      pack: pack,
                      number: level + 1,
                      progress: _LevelProgress.of(widget.games[level]),
                      selected: _selection == level,
                      onTap: () => setState(() => _selection = level),
                    ),
                ],
              ),
            ),
            _PickerConfirmation(
              label: progress == _LevelProgress.ajar ? 'Продолжить' : 'Играть',
              onPressed: () => Navigator.of(context).pop(_selection),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelShell extends StatelessWidget {
  const _LevelShell({
    required this.pack,
    required this.number,
    required this.progress,
    required this.selected,
    required this.onTap,
  });

  final LevelPack pack;
  final int number;
  final _LevelProgress progress;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glow = pack.backdrop.selectionGlow;
    final numberPosition = switch (progress) {
      _LevelProgress.closed => -.10,
      _LevelProgress.ajar => -.22,
      _LevelProgress.open => .53,
    };
    return Semantics(
      label: 'Уровень $number. ${progress.label}',
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: ExcludeSemantics(
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 2,
                bottom: 2,
                left: -7,
                right: -7,
                child: AnimatedOpacity(
                  opacity: selected ? 1 : 0,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          glow,
                          glow.withValues(alpha: .72),
                          glow.withValues(alpha: 0),
                        ],
                        stops: const [.16, .50, 1],
                        radius: .59,
                      ),
                    ),
                  ),
                ),
              ),
              Center(
                child: FractionallySizedBox(
                  widthFactor: .86,
                  heightFactor: .90,
                  child: Image.asset(
                    '$_art${pack.name}-${progress.name}.webp',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              Align(
                alignment: Alignment(0, numberPosition),
                child: CeramicStamp('$number', size: 23),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerConfirmation extends StatelessWidget {
  const _PickerConfirmation({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: LagoonButton(glass: true, label: label, onPressed: onPressed),
      ),
    );
  }
}

class _PickerPage extends StatelessWidget {
  const _PickerPage({
    required this.title,
    required this.content,
    this.backdrop,
  });

  final String title;
  final Widget Function(double height) content;
  final OceanBackdrop? backdrop;

  @override
  Widget build(BuildContext context) {
    final backdrop = this.backdrop;
    return Scaffold(
      appBar: AppBar(title: Text(title), centerTitle: true),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xffe7f8ee), Color(0xffb8e2d7)],
              ),
            ),
          ),
          if (backdrop != null)
            Positioned.fill(
              left: -6,
              right: -6,
              top: -6,
              bottom: -6,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Image(image: backdrop.image, fit: BoxFit.cover),
              ),
            ),
          SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, viewport) => SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: content(viewport.maxHeight),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
