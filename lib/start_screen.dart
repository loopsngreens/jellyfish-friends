import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_icon.dart';
import 'glass_icon_button.dart';
import 'levels.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.pack,
    required this.resumeTitle,
    required this.onPlay,
    required this.onChooseField,
    required this.onRules,
  });

  final LevelPack pack;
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
          final tallPortrait = !wide && pack != LevelPack.sandyCove;
          final aspect = wide ? 1672 / 941 : (tallPortrait ? 390 / 844 : 2 / 3);
          final artwork = Image.asset(
            pack.startAsset(wide: wide),
            excludeFromSemantics: true,
          );
          // The tall paintings use the whole width for the group of friends.
          final artWidth = tallPortrait
              ? width
              : (height * aspect).clamp(width, width / (wide ? .40 : .89));
          final waterEnd = tallPortrait ? .255 : .20;
          final sandStart = tallPortrait ? .66 : .72;
          final sceneHeight = artWidth / aspect * (sandStart - waterEnd);
          final spaceForMenu = math.max(0.0, height - sceneHeight);
          final moonlit = pack == LevelPack.seaGlass;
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
                                  style: TextStyle(
                                    color: moonlit
                                        ? const Color(0xff11293f)
                                        : colors.primary,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: moonlit
                                  ? const Color(0xff091b36)
                                  : colors.onSurface,
                              fontSize: width < 360 ? 36 : 46,
                              height: 1.05,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.8,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Собери медуз в одну компанию',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: moonlit
                                ? const Color(0xff0c1d2a)
                                : const Color(0xff365b5c),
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
                            style: TextStyle(
                              color: moonlit
                                  ? const Color(0xff19353e)
                                  : const Color(0xff365b5c),
                            ),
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
