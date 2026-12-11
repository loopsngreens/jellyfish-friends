import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_icon.dart';
import 'glass_icon_button.dart';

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
      backgroundColor: const Color(0xffd4eee4),
      body: LayoutBuilder(
        builder: (context, viewport) {
          final width = viewport.maxWidth;
          final height = viewport.maxHeight;
          final wide = width >= height * .78;
          final aspect = wide ? 1672 / 941 : 1024 / 1536;
          final artwork = Image.asset(
            wide
                ? 'assets/backgrounds/start-pearl-bubble-wide.webp'
                : 'assets/backgrounds/start-pearl-bubble.webp',
            excludeFromSemantics: true,
          );
          // Crop only the scenery at the sides. The friends occupy the middle
          // third of the panorama and nearly the full width of the portrait.
          final artWidth = (height * aspect).clamp(
            width,
            width / (wide ? .40 : .89),
          );
          const waterEnd = .20;
          const sandStart = .72;
          final sceneHeight = artWidth / aspect * (sandStart - waterEnd);
          final spaceForMenu = math.max(0.0, height - sceneHeight);
          Widget band(
            double top,
            double bottom,
            double minHeight, [
            Widget? child,
          ]) => _ArtworkBand(
            artwork: artwork,
            widthFactor: width / artWidth,
            top: top,
            bottom: bottom,
            minHeight: minHeight,
            child: child,
          );

          return SingleChildScrollView(
            child: Column(
              children: [
                band(
                  0,
                  waterEnd,
                  spaceForMenu * .43,
                  SafeArea(
                    bottom: false,
                    minimum: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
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
                              fontSize: width < 360 ? 36 : 46,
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
                      ],
                    ),
                  ),
                ),
                band(waterEnd, sandStart, sceneHeight),
                band(
                  sandStart,
                  1,
                  spaceForMenu * .57,
                  SafeArea(
                    top: false,
                    minimum: const EdgeInsets.fromLTRB(8, 12, 8, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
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
                                icon: const GameIcon(GameSymbol.play, size: 40),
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
                        ),
                        if (resumeTitle != null) ...[
                          const SizedBox(height: 7),
                          Text(
                            resumeTitle!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xff365b5c)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// The middle band keeps the painted characters in proportion. Only the empty
// water and sand stretch to accommodate safe areas, controls and larger text.
class _ArtworkBand extends StatelessWidget {
  const _ArtworkBand({
    required this.artwork,
    required this.widthFactor,
    required this.top,
    required this.bottom,
    required this.minHeight,
    this.child,
  });

  final Image artwork;
  final double widthFactor;
  final double top;
  final double bottom;
  final double minHeight;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final fraction = bottom - top;
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: FittedBox(
            fit: BoxFit.fill,
            child: ClipRect(
              child: Align(
                widthFactor: widthFactor,
                heightFactor: fraction,
                alignment: Alignment(0, 2 * top / (1 - fraction) - 1),
                child: artwork,
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: minHeight,
            minWidth: double.infinity,
          ),
          child: Center(child: child),
        ),
      ],
    );
  }
}
