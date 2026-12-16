import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_icon.dart';
import 'game_mode.dart';
import 'glass_icon_button.dart';
import 'levels.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required LevelPack this.pack,
    this.mode = GameMode.waters,
    this.onSwitch,
    required this.resumeTitle,
    required this.onPlay,
    required this.onChooseField,
    required this.onRules,
  }) : extraBay = null;

  const StartScreen.additionalBay({
    super.key,
    required String bay,
    required this.resumeTitle,
    required this.onPlay,
    required this.onChooseField,
    required this.onRules,
  }) : mode = GameMode.waters,
       onSwitch = null,
       extraBay = bay,
       pack = null;

  final String? extraBay;
  final LevelPack? pack;
  final String? resumeTitle;
  final VoidCallback onPlay;
  final VoidCallback? onChooseField;
  final VoidCallback? onRules;
  final GameMode mode;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffd4eee4),
      body: LayoutBuilder(
        builder: (context, viewport) {
          final width = viewport.maxWidth;
          final height = viewport.maxHeight;
          final wide = width >= height * .78;
          final tallPortrait = !wide && pack != LevelPack.sandyCove;
          final aspect = wide
              ? 1672 / 941
              : (extraBay != null
                    ? 910 / 1729
                    : tallPortrait
                    ? 390 / 844
                    : 2 / 3);
          final artwork = Image.asset(
            pack?.startAsset(wide: wide) ??
                'assets/level_picker/$extraBay-${wide ? "wide" : "portrait"}.webp',
            excludeFromSemantics: true,
          );
          // The tall paintings use the whole width for the group of friends.
          final waterEnd = tallPortrait ? .255 : .20;
          final sandStart = tallPortrait ? .66 : .72;
          final available = onSwitch == null
              ? height
              : math.min(height, (height - 355) / (sandStart - waterEnd));
          final artWidth = tallPortrait
              ? width
              : (available * aspect).clamp(width, width / (wide ? .40 : .89));
          final sceneHeight = artWidth / aspect * (sandStart - waterEnd);
          final spaceForMenu = math.max(0.0, height - sceneHeight);
          final compact = onSwitch != null && spaceForMenu < 380;
          // Reserve the two-line selector, buttons and caption on short screens.
          final headerHeight = compact
              ? math.min(spaceForMenu * .38, math.max(0.0, spaceForMenu - 199))
              : spaceForMenu * (onSwitch == null ? .43 : .38);
          final logoWidth = compact
              ? ((headerHeight - 38) * 352 / 81).clamp(200.0, 352.0)
              : 352.0;
          final moonlit = pack == LevelPack.seaGlass;
          Widget band(
            double top,
            double bottom,
            double minHeight, {
            Widget? child,
            Alignment alignment = Alignment.center,
          }) => _ArtworkBand(
            artwork: artwork,
            widthFactor: width / artWidth,
            top: top,
            bottom: bottom,
            minHeight: minHeight,
            alignment: alignment,
            child: child,
          );

          final screen = SingleChildScrollView(
            child: Column(
              children: [
                band(
                  0,
                  waterEnd,
                  headerHeight,
                  alignment: const Alignment(0, -.30),
                  child: SafeArea(
                    bottom: false,
                    minimum: compact
                        ? const EdgeInsets.fromLTRB(16, 6, 16, 4)
                        : const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          header: true,
                          label: 'Jellyfish Friends',
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: logoWidth),
                            child: AspectRatio(
                              aspectRatio: 352 / 81,
                              child: Image.asset(
                                'assets/branding/title-milk-pearl.webp',
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Головоломка с щупальцами',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              shadows: extraBay == null
                                  ? null
                                  : const [
                                      Shadow(
                                        color: Color(0xff103436),
                                        blurRadius: 5,
                                      ),
                                    ],
                              color: extraBay != null
                                  ? const Color(0xfffffafa)
                                  : moonlit
                                  ? const Color(0xff0c1d2a)
                                  : const Color(0xff365b5c),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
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
                  spaceForMenu - headerHeight,
                  child: SafeArea(
                    top: false,
                    minimum: compact
                        ? const EdgeInsets.fromLTRB(8, 4, 8, 5)
                        : const EdgeInsets.fromLTRB(8, 12, 8, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onSwitch != null) ...[
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 370),
                            child: ModeSwitch(mode, onSwitch!),
                          ),
                          SizedBox(height: compact ? 2 : 7),
                        ],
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
                        if (resumeTitle != null || onSwitch != null) ...[
                          SizedBox(height: compact ? 2 : 7),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              resumeTitle ?? '',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: moonlit
                                    ? const Color(0xff19353e)
                                    : const Color(0xff365b5c),
                              ),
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
          return onSwitch == null
              ? screen
              : ModeSwipe(onSwitch: onSwitch!, child: screen);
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
    required this.alignment,
    this.child,
  });

  final Image artwork;
  final double widthFactor;
  final double top;
  final double bottom;
  final double minHeight;
  final Alignment alignment;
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
          child: Align(alignment: alignment, child: child),
        ),
      ],
    );
  }
}
