import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_icon.dart';
import 'glass_icon_button.dart';
import 'ocean_board.dart';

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
  final VoidCallback? onChooseField;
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                GlassIconButton(
                                  size: 64,
                                  label: 'Уровни',
                                  icon: const GameIcon(
                                    GameSymbol.levels,
                                    size: 31,
                                  ),
                                  onPressed: onChooseField,
                                ),
                                const SizedBox(width: 12),
                                GlassIconButton(
                                  size: 84,
                                  primary: true,
                                  label: resumeTitle == null
                                      ? 'Играть'
                                      : 'Продолжить',
                                  icon: const GameIcon(
                                    GameSymbol.play,
                                    size: 40,
                                  ),
                                  onPressed: onPlay,
                                ),
                                const SizedBox(width: 12),
                                GlassIconButton(
                                  size: 64,
                                  label: 'Правила',
                                  icon: const GameIcon(
                                    GameSymbol.rules,
                                    size: 31,
                                  ),
                                  onPressed: onRules,
                                ),
                              ],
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
