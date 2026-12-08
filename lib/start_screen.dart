import 'package:material_ui/material_ui.dart';

import 'ocean_board.dart';
import 'puzzle.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.resumeTitle,
    required this.onPlay,
    required this.onChooseField,
    required this.onRules,
  });

  final String? resumeTitle;
  final VoidCallback onPlay;
  final VoidCallback onChooseField;
  final VoidCallback onRules;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff082943),
          image: DecorationImage(
            image: OceanBackdrop.moonReef.image,
            fit: BoxFit.cover,
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xf005162c),
                Color(0x53071e36),
                Color(0x57061b31),
                Color(0xea06182b),
                Color(0xff06182b),
              ],
              stops: [0, .28, .54, .83, 1],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, viewport) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: viewport.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 28, 22, 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text.rich(
                                TextSpan(
                                  text: 'Jellyfish ',
                                  children: [
                                    TextSpan(
                                      text: 'Friends',
                                      style: TextStyle(color: colors.primary),
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontSize: viewport.maxWidth < 360 ? 36 : 46,
                                  height: 1.05,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Собери медуз в одну компанию',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xffd5edf6),
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const _MeetingScene(),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: onPlay,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(54),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      resumeTitle == null
                                          ? 'Играть'
                                          : 'Продолжить',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                            if (resumeTitle != null) ...[
                              const SizedBox(height: 7),
                              Text(
                                resumeTitle!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xffd5edf6),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 4,
                              children: [
                                TextButton(
                                  onPressed: onChooseField,
                                  child: const Text('Выбрать поле'),
                                ),
                                TextButton(
                                  onPressed: onRules,
                                  child: const Text('Как играть'),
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
        ),
      ),
    );
  }
}

class _MeetingScene extends StatelessWidget {
  const _MeetingScene();

  static const _blue = Alignment(-.27, -.28);
  static const _pink = Alignment(.57, -.28);
  static const _violet = Alignment(-.27, .61);

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1.18,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final width = bounds.maxWidth;
            final size = Size(width, bounds.maxHeight);
            return CustomPaint(
              painter: const _MeetingLinks(),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          radius: .57,
                          colors: [Color(0x255ddbe1), Color(0x005ddbe1)],
                        ),
                      ),
                    ),
                  ),
                  for (final (center, scale, number, tilt, face) in const [
                    (_violet, .24, 3, -.18, JellyFace.boy),
                    (_pink, .31, 2, .17, JellyFace.boy),
                    (_blue, .44, 1, -.12, JellyFace.girl),
                  ])
                    Positioned(
                      left: center.alongSize(size).dx - width * scale / 2,
                      top: center.alongSize(size).dy - width * scale / 2,
                      child: Transform.rotate(
                        angle: tilt,
                        child: JellyMark(
                          size: width * scale,
                          number: number,
                          free: 0,
                          face: face,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MeetingLinks extends CustomPainter {
  const _MeetingLinks();

  @override
  void paint(Canvas canvas, Size size) {
    final blue = _MeetingScene._blue.alongSize(size);
    final links = Path()
      ..moveTo(
        _MeetingScene._pink.alongSize(size).dx,
        _MeetingScene._pink.alongSize(size).dy,
      )
      ..lineTo(blue.dx, blue.dy)
      ..lineTo(
        _MeetingScene._violet.alongSize(size).dx,
        _MeetingScene._violet.alongSize(size).dy,
      );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffb8fdef);
    canvas.drawPath(
      links,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..color = const Color(0xa089ffdf)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(links, stroke);
  }

  @override
  bool shouldRepaint(covariant _MeetingLinks oldDelegate) => false;
}

Future<int?> pickField(
  BuildContext context, {
  required List<Game> games,
  required List<OceanBackdrop> backdrops,
  int? currentLevel,
}) {
  return Navigator.of(context).push<int>(
    MaterialPageRoute(
      builder: (context) => _FieldPicker(
        games: games,
        backdrops: backdrops,
        currentLevel: currentLevel,
      ),
    ),
  );
}

class _FieldPicker extends StatelessWidget {
  const _FieldPicker({
    required this.games,
    required this.backdrops,
    required this.currentLevel,
  });

  final List<Game> games;
  final List<OceanBackdrop> backdrops;
  final int? currentLevel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xff102b40),
        title: const Text('Выбрать поле'),
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topLeft,
            radius: 1.12,
            colors: [Color(0xff1b4c58), Color(0xff0a2032)],
          ),
        ),
        child: SizedBox.expand(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    children: [
                      for (final (index, game) in games.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _FieldCard(
                            game: game,
                            backdrop: backdrops[index % backdrops.length],
                            selected: currentLevel == index,
                            onPressed: () => Navigator.of(context).pop(index),
                          ),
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

class _FieldCard extends StatelessWidget {
  const _FieldCard({
    required this.game,
    required this.backdrop,
    required this.selected,
    required this.onPressed,
  });

  final Game game;
  final OceanBackdrop backdrop;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final won = game.won;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.onSurface,
          backgroundColor: selected
              ? const Color(0xff1c4856)
              : const Color(0xff142f43),
          side: BorderSide(
            color: selected ? colors.primary : const Color(0xff40667b),
          ),
          padding: const EdgeInsets.fromLTRB(7, 7, 12, 7),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image(
                image: backdrop.image,
                width: 76,
                height: 56,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.puzzle.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    won ? 'Пройдено' : (game.canUndo ? 'Начато' : 'Не начато'),
                    style: TextStyle(
                      fontSize: 14,
                      color: won ? colors.primary : const Color(0xffadc6d9),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              won ? Icons.check_circle_outline_rounded : Icons.chevron_right,
              size: 21,
              color: won ? colors.primary : colors.onSurface,
            ),
          ],
        ),
      ),
    );
  }
}
