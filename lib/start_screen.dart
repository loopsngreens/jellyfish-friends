import 'package:material_ui/material_ui.dart';

import 'levels.dart';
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
          color: const Color(0xffd4eee4),
          image: DecorationImage(
            image: OceanBackdrop.sunnyCove.image,
            fit: BoxFit.cover,
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xf2f1faf0),
                Color(0x66eef9e8),
                Color(0x00ecf9ee),
                Color(0xbbeaf8ef),
                Color(0xffeff9f0),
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
                                color: Color(0xff365b5c),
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
                                  color: Color(0xff365b5c),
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
                                  child: const Text('Выбрать пак'),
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
                          colors: [Color(0x85f4fff0), Color(0x00f4fff0)],
                        ),
                      ),
                    ),
                  ),
                  for (final (center, scale, backdrop, tilt, face) in const [
                    (
                      _violet,
                      .24,
                      OceanBackdrop.coralGarden,
                      -.18,
                      JellyFace.boy,
                    ),
                    (_pink, .31, OceanBackdrop.seaGlass, .17, JellyFace.boy),
                    (_blue, .44, OceanBackdrop.sunnyCove, -.12, JellyFace.girl),
                  ])
                    Positioned(
                      left: center.alongSize(size).dx - width * scale / 2,
                      top: center.alongSize(size).dy - width * scale / 2,
                      child: Transform.rotate(
                        angle: tilt,
                        child: JellyMark(
                          size: width * scale,
                          backdrop: backdrop,
                          free: 2,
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
      ..color = const Color(0xff246b64);
    canvas.drawPath(
      links,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..color = const Color(0xaaf8fff3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(links, stroke);
  }

  @override
  bool shouldRepaint(covariant _MeetingLinks oldDelegate) => false;
}

Future<int?> pickField(BuildContext context, {required List<Game> games}) {
  return Navigator.of(context)
      .push<int>(MaterialPageRoute(builder: (_) => _PackPicker(games: games)));
}

class _PackPicker extends StatelessWidget {
  const _PackPicker({required this.games});

  final List<Game> games;

  Future<void> _choosePack(BuildContext context, LevelPack pack) async {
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
    final colors = Theme.of(context).colorScheme;
    return _PickerPage(
      title: 'Выбрать пак',
      children: [
        for (final pack in LevelPack.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton(
              onPressed: () => _choosePack(context, pack),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.onSurface,
                backgroundColor: colors.surface,
                side: BorderSide(color: colors.outlineVariant),
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 86,
                      height: 78,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          image: DecorationImage(
                            image: pack.backdrop.image,
                            fit: BoxFit.cover,
                          ),
                        ),
                        child: Center(
                          child: JellyMark(size: 53, backdrop: pack.backdrop),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pack.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Уровни ${pack.firstLevel + 1}–${pack.endLevel}',
                          style: TextStyle(
                            fontSize: 14,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _FieldPicker extends StatelessWidget {
  const _FieldPicker({required this.games, required this.pack});

  final List<Game> games;
  final LevelPack pack;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return _PickerPage(
      title: pack.title,
      backdrop: pack.backdrop,
      children: [
        for (var index = pack.firstLevel; index < pack.endLevel; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              margin: EdgeInsets.zero,
              color: colors.surface,
              child: ListTile(
                title: Text(games[index].puzzle.title),
                subtitle: Text(
                  games[index].won
                      ? 'Пройдено'
                      : (games[index].canUndo ? 'Начато' : 'Не начато'),
                ),
                trailing: Icon(
                  games[index].won
                      ? Icons.check_circle_outline_rounded
                      : Icons.chevron_right,
                ),
                onTap: () => Navigator.of(context).pop(index),
              ),
            ),
          ),
      ],
    );
  }
}

class _PickerPage extends StatelessWidget {
  const _PickerPage({
    required this.title,
    required this.children,
    this.backdrop,
  });

  final String title;
  final List<Widget> children;
  final OceanBackdrop? backdrop;

  @override
  Widget build(BuildContext context) {
    final backdrop = this.backdrop;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xffdaf2e7),
          image: backdrop == null
              ? null
              : DecorationImage(image: backdrop.image, fit: BoxFit.cover),
        ),
        child: SizedBox.expand(
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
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
