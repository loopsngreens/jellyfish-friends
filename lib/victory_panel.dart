import 'package:material_ui/material_ui.dart';

import 'button_feedback.dart';
import 'levels.dart';
import 'victory_shell.dart';

part 'victory_glass.dart';

class VictoryPanel extends StatelessWidget {
  const VictoryPanel({
    super.key,
    required this.pack,
    required this.animate,
    required this.onNext,
  });

  static const windowArtwork = AssetImage(
    'assets/controls/victory-carved-glass.webp',
  );
  static const _padding = EdgeInsets.fromLTRB(24, 0, 24, 29);

  final LevelPack pack;
  final bool animate;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final (tint, ink) = switch (pack) {
      LevelPack.sandyCove => (const Color(0xffa8cdc0), const Color(0xff1b4943)),
      LevelPack.seaGlass => (const Color(0xffb1c9df), const Color(0xff28425e)),
      LevelPack.coralGarden => (
        const Color(0xffdeb4a6),
        const Color(0xff583b38),
      ),
    };
    final glass = _seaGlass(tint);
    final carvedGlass = DecorationImage(
      image: windowArtwork,
      fit: BoxFit.fill,
      colorFilter: _glassTint(tint, 222),
    );
    final next = onNext;
    final play =
        animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.reduceMotionOf(context);

    return LayoutBuilder(
      builder: (context, viewport) {
        final side = (viewport.maxHeight * .36).clamp(94.0, 174.0);
        final windowTop = side / 2;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: play ? 0.0 : 1.0, end: 1.0),
                duration: play
                    ? const Duration(milliseconds: 760)
                    : Duration.zero,
                curve: Curves.easeInOutCubic,
                builder: (context, opening, _) {
                  final blend = play ? opening : 1.0;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        top: windowTop,
                        child: _VictoryWindow(
                          glass: carvedGlass,
                          ink: ink,
                          pearlY:
                              VictoryShell.pearlHeight(pack) * side - windowTop,
                          shellBottom: side - windowTop,
                          reflection: blend,
                        ),
                      ),
                      Padding(
                        padding: _padding,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: VictoryShell(
                                pack: pack,
                                side: side,
                                blend: blend,
                              ),
                            ),
                            const SizedBox(height: 11),
                            Semantics(
                              header: true,
                              liveRegion: true,
                              child: Text(
                                'Уровень пройден!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (next != null) ...[
                              const SizedBox(height: 16),
                              Center(
                                child: _NextLevelButton(
                                  glass: glass,
                                  ink: ink,
                                  reflection: blend,
                                  onPressed: next,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NextLevelButton extends StatelessWidget {
  const _NextLevelButton({
    required this.glass,
    required this.ink,
    required this.reflection,
    required this.onPressed,
  });

  final DecorationImage glass;
  final Color ink;
  final double reflection;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 220),
    child: ButtonFeedback(
      builder: (states) => DecoratedBox(
        decoration: BoxDecoration(
          image: glass,
          borderRadius: BorderRadius.circular(19),
          boxShadow: [
            BoxShadow(
              color: ink.withValues(alpha: .23),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: CustomPaint(
          painter: _ButtonReflection(reflection),
          child: TextButton(
            statesController: states,
            onPressed: onPressed,
            style:
                TextButton.styleFrom(
                  foregroundColor: ink,
                  minimumSize: const Size(0, 52),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 9,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ).copyWith(
                  overlayColor: TextButtonTheme.of(context).style?.overlayColor,
                ),
            child: const Text('Следующий уровень', textAlign: TextAlign.center),
          ),
        ),
      ),
    ),
  );
}

DecorationImage _seaGlass(Color tint) {
  // Recolor the midtone while keeping the frosted highlights and the edge of
  // the glass artwork used on the start screen.
  return DecorationImage(
    image: const AssetImage('assets/controls/home-glass.webp'),
    scale: 3,
    centerSlice: const Rect.fromLTRB(24, 16, 306, 49),
    colorFilter: _glassTint(tint, 211),
  );
}

ColorFilter _glassTint(Color tint, double sourceMidtone) => ColorFilter.matrix([
  for (final channel in [tint.r, tint.g, tint.b]) ...[
    .2126,
    .7152,
    .0722,
    0.0,
    channel * 255 - sourceMidtone,
  ],
  0,
  0,
  0,
  1,
  0,
]);
