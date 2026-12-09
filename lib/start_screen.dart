import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brush_icon.dart';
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
                            _StartButton(
                              prominent: true,
                              onPressed: onPlay,
                              label: resumeTitle == null
                                  ? 'Играть'
                                  : 'Продолжить',
                              mark: 'forward',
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
                            const SizedBox(height: 5),
                            _StartButton(
                              onPressed: onChooseField,
                              label: 'Уровни',
                              mark: 'levels',
                            ),
                            const SizedBox(height: 3),
                            _StartButton(
                              onPressed: onRules,
                              label: 'Правила',
                              mark: 'rules',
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

class _StartButton extends StatelessWidget {
  const _StartButton({
    required this.onPressed,
    required this.label,
    required this.mark,
    this.prominent = false,
  });

  static const _ink = Color(0xff193f41);

  final VoidCallback onPressed;
  final String label;
  final String mark;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final icon = BrushIcon(mark, size: prominent ? 23 : 22, color: _ink);
    const gap = SizedBox(width: 7);
    return Align(
      child: SizedBox(
        width: prominent ? 330 : 260,
        child: DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(
                prominent
                    ? 'assets/controls/home-glass.webp'
                    : 'assets/controls/home-sand.webp',
              ),
              fit: BoxFit.fill,
            ),
          ),
          child: TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              foregroundColor: _ink,
              minimumSize: Size.fromHeight(prominent ? 65 : 54),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: prominent ? 20 : 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!prominent) ...[icon, gap],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
                if (prominent) ...[gap, icon],
              ],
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

  Widget _link({
    required OceanBackdrop backdrop,
    required Offset root,
    required Offset clasp,
  }) {
    // Match the painted root and curl on each sprite to the two anchors.
    final (rootX, tipX, tipY) = switch (backdrop) {
      OceanBackdrop.sunnyCove => (.70, .39, .85),
      OceanBackdrop.seaGlass => (.61, .52, .86),
      OceanBackdrop.coralGarden => (.68, .81, .85),
    };
    final span = clasp - root;
    final width = span.distance * .48;
    final tipShift = (tipX - rootX) * width;
    final tipDepth = math.sqrt(span.distanceSquared - tipShift * tipShift);
    return Positioned(
      left: root.dx - rootX * width,
      top: root.dy,
      width: width,
      height: tipDepth / tipY,
      child: Transform.rotate(
        angle: span.direction - math.atan2(tipDepth, tipShift),
        alignment: Alignment(rootX * 2 - 1, -1),
        child: Image(image: backdrop.tentacle, fit: BoxFit.fill),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1.18,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final width = bounds.maxWidth;
            final size = Size(width, bounds.maxHeight);
            final pinkClasp = const Alignment(.30, .13).alongSize(size);
            final violetClasp = const Alignment(-.70, .32).alongSize(size);
            return Stack(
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
                _link(
                  backdrop: OceanBackdrop.sunnyCove,
                  root: _blue.alongSize(size) + Offset(.14, .05) * width,
                  clasp: pinkClasp,
                ),
                _link(
                  backdrop: OceanBackdrop.seaGlass,
                  root: _pink.alongSize(size) + Offset(-.085, .05) * width,
                  clasp: pinkClasp,
                ),
                _link(
                  backdrop: OceanBackdrop.coralGarden,
                  root: _violet.alongSize(size) + Offset(-.035, .035) * width,
                  clasp: violetClasp,
                ),
                _link(
                  backdrop: OceanBackdrop.sunnyCove,
                  root: _blue.alongSize(size) + Offset(-.08, .085) * width,
                  clasp: violetClasp,
                ),
                for (final (center, scale, backdrop, tilt) in const [
                  (_violet, .24, OceanBackdrop.coralGarden, -.18),
                  (_pink, .31, OceanBackdrop.seaGlass, .17),
                  (_blue, .44, OceanBackdrop.sunnyCove, -.12),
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
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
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
                  const BrushIcon('chevron', size: 20),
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
                trailing: BrushIcon(games[index].won ? 'done' : 'chevron'),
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
