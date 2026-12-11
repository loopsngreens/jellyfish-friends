import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'button_feedback.dart';
import 'ceramic_stamp.dart';
import 'game_icon.dart';
import 'glass_icon_button.dart';
import 'levels.dart';
import 'ocean_board.dart';
import 'puzzle.dart';

const _art = 'assets/level_picker/';

Future<int?> pickField(BuildContext context, {required List<Game> games}) {
  return Navigator.of(context)
      .push<int>(MaterialPageRoute(builder: (_) => _PackPicker(games: games)));
}

class _PackPicker extends StatelessWidget {
  const _PackPicker({required this.games});

  final List<Game> games;

  Future<void> _openPack(BuildContext context, LevelPack pack) async {
    final navigator = Navigator.of(context);
    final level = await navigator.push<int>(
      MaterialPageRoute(
        builder: (_) => _FieldPicker(games: games, pack: pack),
      ),
    );
    if (context.mounted && level != null) navigator.pop(level);
  }

  @override
  Widget build(BuildContext context) {
    return _PickerPage(
      title: 'Выбрать бухту',
      content: (height) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Center(
          child: Padding(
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
                        SizedBox(
                          width: side,
                          child: _CoveWindow(
                            pack: pack,
                            onTap: () => _openPack(context, pack),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoveWindow extends StatelessWidget {
  const _CoveWindow({required this.pack, required this.onTap});

  final LevelPack pack;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final range = '${pack.firstLevel + 1}–${pack.endLevel}';
    final tint = switch (pack) {
      LevelPack.sandyCove => const Color(0xffb6eedc),
      LevelPack.seaGlass => const Color(0xffbdd8ff),
      LevelPack.coralGarden => const Color(0xffffd4c6),
    };
    return Semantics(
      label: '${pack.title}. Уровни $range',
      button: true,
      child: ButtonFeedback(
        builder: (states) => InkWell(
          statesController: states,
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final width = bounds.maxWidth;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Padding(
                            padding: EdgeInsets.all(width * .105),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(width * .14),
                              child: Image.asset(
                                '$_art${pack.name}-window.webp',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Image.asset(
                            '${_art}porthole-glass.webp',
                            fit: BoxFit.contain,
                            color: tint,
                            colorBlendMode: BlendMode.modulate,
                          ),
                          Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: width * .21,
                              ),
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
                const SizedBox(height: 5),
                Text(
                  pack.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldPicker extends StatelessWidget {
  const _FieldPicker({required this.games, required this.pack});

  final List<Game> games;
  final LevelPack pack;

  @override
  Widget build(BuildContext context) {
    return _PickerPage(
      title: pack.title,
      backdrop: pack.backdrop,
      content: (height) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            child: LayoutBuilder(
              builder: (context, bounds) {
                const spacing = 12.0;
                final side = ((bounds.maxWidth - 2 * spacing) / 3)
                    .floorToDouble();
                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: spacing,
                  runSpacing: 14,
                  children: [
                    for (
                      var level = pack.firstLevel;
                      level < pack.endLevel;
                      level++
                    )
                      SizedBox.square(
                        dimension: side,
                        child: _LevelShell(
                          pack: pack,
                          number: level + 1,
                          progress: LevelProgress.of(games[level]),
                          onTap: () => Navigator.of(context).pop(level),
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

class _LevelShell extends StatelessWidget {
  const _LevelShell({
    required this.pack,
    required this.number,
    required this.progress,
    required this.onTap,
  });

  final LevelPack pack;
  final int number;
  final LevelProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final numberPosition = switch (progress) {
      LevelProgress.closed => -.10,
      LevelProgress.ajar => -.22,
      LevelProgress.open => .53,
    };
    return Semantics(
      label: 'Уровень $number. ${progress.label}',
      button: true,
      child: ButtonFeedback(
        builder: (states) => InkWell(
          statesController: states,
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: ExcludeSemantics(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: FractionallySizedBox(
                    widthFactor: .86,
                    heightFactor: .90,
                    child: Image.asset(
                      pack.shellAsset(progress),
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
      appBar: AppBar(
        title: Text(title),
        centerTitle: true,
        leading: Center(
          child: GlassIconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            label: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const GameIcon(GameSymbol.back),
          ),
        ),
      ),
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
