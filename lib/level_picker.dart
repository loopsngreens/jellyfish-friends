import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'button_feedback.dart';
import 'depth_boards.dart';
import 'depths.dart' show gardenStart;
import 'ceramic_stamp.dart';
import 'game_icon.dart';
import 'game_mode.dart';
import 'glass_icon_button.dart';
import 'levels.dart';
import 'puzzle.dart';

const _art = 'assets/level_picker/';

Future<int?> pickField(
  BuildContext context, {
  required List<Game> games,
  required List<Game> depths,
  required GameMode mode,
  required bool tutorialSeen,
  required ValueChanged<GameMode> onMode,
}) {
  return Navigator.of(context).push<int>(
    MaterialPageRoute(
      builder: (_) => StatefulBuilder(
        builder: (context, refresh) {
          void toggle() {
            final next = mode.other;
            onMode(next);
            if (next == GameMode.waters && !tutorialSeen) {
              Navigator.pop(context);
              return;
            }
            refresh(() => mode = next);
          }

          return ModeSwipe(
            onSwitch: toggle,
            child: _PackPicker(
              games: mode == GameMode.depths ? depths : games,
              mode: mode,
              onSwitch: toggle,
            ),
          );
        },
      ),
    ),
  );
}

/// The study has its own numbering and progress, including both preview bays.
Future<int?> pickStudyField(
  BuildContext context,
  List<LevelProgress> progress,
) {
  assert(progress.length == 250);
  return Navigator.of(
    context,
  ).push<int>(MaterialPageRoute(builder: (_) => _PackPicker(study: progress)));
}

typedef _Shelf = ({
  String title,
  _TankArt art,
  AssetImage background,
  String shellPrefix,
  int firstLevel,
  int endLevel,
});

class _PackPicker extends StatelessWidget {
  const _PackPicker({
    this.games,
    this.study,
    this.mode = GameMode.waters,
    this.onSwitch,
  });
  final GameMode mode;
  final VoidCallback? onSwitch;
  final List<Game>? games;
  final List<LevelProgress>? study;

  Iterable<_Shelf> get shelves sync* {
    for (final pack in LevelPack.values) {
      final depths = mode == GameMode.depths;
      final (start, end) = study != null
          ? (pack.index * 50, (pack.index + 1) * 50)
          : depths
          ? switch (pack) {
              LevelPack.sandyCove => (0, depthBoards.length),
              LevelPack.seaGlass => (depthBoards.length, gardenStart),
              LevelPack.coralGarden => (gardenStart, games!.length),
            }
          : (pack.firstLevel, pack.endLevel);
      yield (
        title: pack.title,
        art: _packArt(pack),
        background: pack.backdrop.image,
        shellPrefix: pack.name,
        firstLevel: start,
        endLevel: end,
      );
    }
    if (study != null) {
      for (final bay in _PreviewBay.values) {
        final start = (LevelPack.values.length + bay.index) * 50;
        yield (
          title: bay.title,
          art: bay.art,
          background: AssetImage(bay.image('picker')),
          shellPrefix: bay.art.id,
          firstLevel: start,
          endLevel: start + 50,
        );
      }
    }
  }

  Future<void> _openPack(BuildContext context, _Shelf pack) async {
    final navigator = Navigator.of(context);
    final level = await navigator.push<int>(
      MaterialPageRoute(
        builder: (_) => _FieldPicker(
          progress: (i) => study?[i] ?? LevelProgress.of(games![i]),
          pack: pack,
        ),
      ),
    );
    if (context.mounted && level != null) navigator.pop(level);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff21bdcb),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            MediaQuery.sizeOf(context).aspectRatio >= 1.3
                ? '${_art}aquariums-wide.webp'
                : '${_art}aquariums-square.webp',
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, screen) {
                final h = screen.maxHeight;
                final w = math.min(
                  math.max(1.0, screen.maxWidth - 20),
                  (h * .51).floorToDouble().clamp(360.0, 510.0),
                );
                final gap = (w * .055 + (h >= 800 ? 12 : 10)).ceilToDouble();
                final tanks = [
                  for (final pack in shelves)
                    _Tank(
                      art: pack.art,
                      title: pack.title,
                      status: pack.firstLevel == pack.endLevel
                          ? null
                          : '${pack.firstLevel + 1}–${pack.endLevel}',
                      width: w,
                      onTap: pack.firstLevel == pack.endLevel
                          ? () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) => _BayPreview(
                                  pack.title,
                                  (wide) => LevelPack.values
                                      .firstWhere(
                                        (p) => p.name == pack.shellPrefix,
                                      )
                                      .startAsset(wide: wide),
                                ),
                              ),
                            )
                          : () => _openPack(context, pack),
                    ),
                  if (study == null)
                    for (final bay in _PreviewBay.values)
                      _Tank(
                        art: bay.art,
                        title: bay.title,
                        width: w,
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => _BayPreview(
                              bay.title,
                              (wide) => bay.image(wide ? 'wide' : 'portrait'),
                            ),
                          ),
                        ),
                      ),
                ];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: w,
                      height: 72,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            left: 0,
                            child: Material(
                              shape: const CircleBorder(),
                              elevation: 3,
                              shadowColor: const Color(0x77006666),
                              child: Ink(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    center: Alignment(-.4, -.56),
                                    radius: .95,
                                    colors: [
                                      Color(0xffffffff),
                                      Color(0xfffff8d9),
                                      Color(0xfff4cedd),
                                      Color(0xffb4eef2),
                                      Color(0xfffff1ce),
                                    ],
                                  ),
                                ),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.of(context).maybePop(),
                                  child: SizedBox.square(
                                    dimension: 46,
                                    child: Semantics(
                                      button: true,
                                      label: MaterialLocalizations.of(context)
                                          .backButtonTooltip,
                                      child: const Icon(
                                        Icons.chevron_left_rounded,
                                        size: 38,
                                        color: Color(0xff13636b),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 48,
                            right: math.max(0.0, 48 - w * .08),
                            child: Semantics(
                              header: true,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Выбрать бухту',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: math.min(40.0, w * .085),
                                    color: _ink,
                                    shadows: const [
                                      Shadow(
                                        color: Color(0xffffffff),
                                        offset: Offset(0, 2),
                                      ),
                                      Shadow(
                                        color: Color(0xffffffff),
                                        blurRadius: 9,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onSwitch != null)
                      SizedBox(
                        width: w,
                        child: ModeSwitch(mode, onSwitch!, compact: true),
                      ),
                    Flexible(
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context)
                            .copyWith(scrollbars: false),
                        child: SingleChildScrollView(
                          padding: EdgeInsets.only(
                            top: 20,
                            bottom: 14 + w * .08,
                          ),
                          child: SizedBox(
                            width: screen.maxWidth,
                            child: Column(
                              children: [
                                for (final (index, tank) in tanks.indexed) ...[
                                  if (index > 0) SizedBox(height: gap),
                                  tank,
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

const _ink = Color(0xff03494d);

// Measure the glass rim, ignoring protruding tentacles and highlights.
// See DESIGN_SYSTEM.md for the template and the registration checklist.
class _TankArt {
  const _TankArt(
    this.id,
    this.source,
    this.rim, {
    this.font = .0765,
    this.squeeze = .94,
    this.shift = 0,
  });
  final String id;
  final Size source;
  final Rect rim;
  final double font, squeeze, shift;

  Widget artwork(double w) {
    final scale = w * .43 / rim.height;

    final left = source.width * .451;
    final right = rim.right - source.width * .18;
    final seam = (left - rim.left) * scale;
    final end = w - (rim.right - right) * scale;

    // Three views of the same cached image. Unlike drawImageNine, the
    // regular Image path filters tiny highlights when downsampling on web.
    Widget slice(double x, double to, double start, double stop) {
      final sx = (to - x) / (stop - start);
      return Positioned(
        left: x,
        width: to - x,
        top: 0,
        bottom: 0,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: -start * sx,
              width: source.width * sx,
              top: 0,
              bottom: 0,
              child: Image.asset(
                '${_art}$id-aquarium.webp',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ],
        ),
      );
    }

    final margin = rim.left * scale;
    return Positioned(
      left: -margin,
      top: -rim.top * scale,
      width: w + margin + (source.width - rim.right) * scale,
      height: source.height * scale,
      child: Stack(
        children: [
          slice(0, seam + margin, 0, left),
          slice(seam + margin, end + margin, left, right),
          slice(
            end + margin,
            w + margin + (source.width - rim.right) * scale,
            right,
            source.width,
          ),
        ],
      ),
    );
  }
}

_TankArt _packArt(LevelPack pack) => switch (pack) {
  LevelPack.sandyCove => const _TankArt(
    'sandy-cove',
    Size(1873, 840),
    Rect.fromLTRB(5, 57, 1864, 783),
  ),
  LevelPack.seaGlass => const _TankArt(
    'sea-glass',
    Size(1816, 866),
    Rect.fromLTRB(15, 71, 1800, 793),
    font: .071,
    squeeze: .86,
  ),
  LevelPack.coralGarden => const _TankArt(
    'coral-garden',
    Size(1816, 866),
    Rect.fromLTRB(2, 37, 1794, 759),
    font: .071,
    squeeze: .86,
  ),
};

enum _PreviewBay {
  silk(
    'Шёлковый фьорд',
    _TankArt(
      'silk-fjord',
      Size(1882, 836),
      Rect.fromLTRB(0, 63, 1881, 772),
      font: .071,
      shift: .025,
    ),
  ),
  amber(
    'Янтарный лес',
    _TankArt('amber-forest', Size(1818, 865), Rect.fromLTRB(6, 68, 1812, 733)),
  );

  const _PreviewBay(this.title, this.art);
  final String title;
  final _TankArt art;
  String image(String kind) => '${_art}${art.id}-$kind.webp';
}

class _Tank extends StatelessWidget {
  const _Tank({
    required this.art,
    required this.title,
    required this.width,
    required this.onTap,
    this.status,
  });
  final _TankArt art;
  final String title;
  final String? status;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final w = width;
    final h = w * .43;
    final label = status == null ? 'Скоро' : 'Уровни $status';
    return SizedBox(
      width: w,
      height: h,
      child: Semantics(
        button: true,
        label: '$title. $label',
        child: ButtonFeedback(
          builder: (states) => Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    art.artwork(w),
                    Positioned(
                      left: w * .47,
                      width: w * .43,
                      top: art.shift * h,
                      height: h,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: w * art.font * 1.97,
                            child: OverflowBox(
                              maxWidth: w * .43 / art.squeeze,
                              child: Transform.scale(
                                scaleX: art.squeeze,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    title.replaceFirst(' ', '\n'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: w * art.font,
                                      letterSpacing: -w * .0022,
                                      fontWeight: FontWeight.w900,
                                      height: .95,
                                      color: const Color(0xff01353b),
                                      shadows: [
                                        Shadow(
                                          color: const Color(0xa6ffffff),
                                          offset: Offset(0, w * .0022),
                                          blurRadius: w * .0027,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: w * .019),
                          Container(
                            height: w * .075,
                            constraints: BoxConstraints(minWidth: w * .25),
                            padding: EdgeInsets.symmetric(horizontal: w * .019),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(w * .05),
                              border: Border.all(
                                color: const Color(0xe3ffffff),
                                width: w * .003,
                              ),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xeffffef7),
                                  Color(0xedcaf5ec),
                                  Color(0xeffffff7),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0x40124957),
                                  offset: Offset(0, w * .004),
                                  blurRadius: w * .01,
                                ),
                              ],
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                status ?? 'Скоро',
                                style: TextStyle(
                                  color: _ink,
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                  fontSize: w * .053,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: w * .04,
                      top: h * .40,
                      width: w * .05,
                      height: w * .08,
                      child: const RotatedBox(
                        quarterTurns: 2,
                        child: GameIcon(GameSymbol.back),
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  statesController: states,
                  onTap: onTap,
                  customBorder: const StadiumBorder(),
                  focusColor: const Color(0x55fff0a0),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BayPreview extends StatelessWidget {
  const _BayPreview(this.title, this.image);
  final String title;
  final String Function(bool wide) image;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).aspectRatio > 1;
    const glow = [
      Shadow(color: Color(0xff003e47), blurRadius: 9, offset: Offset(0, 2)),
      Shadow(color: Color(0xff003e47), blurRadius: 4),
    ];
    return Scaffold(
      backgroundColor: const Color(0xff064855),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            image(wide),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Stack(
                children: [
                  GlassIconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    label: MaterialLocalizations.of(context).backButtonTooltip,
                    icon: const GameIcon(GameSymbol.back),
                  ),
                  Positioned(
                    top: wide ? 6 : 58,
                    left: wide ? 56 : 6,
                    right: wide ? 56 : 6,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: Color(0xfffff9e8),
                            shadows: glow,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Align(
                    alignment: Alignment(0, .9),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xc003424b),
                        borderRadius: BorderRadius.all(Radius.circular(32)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 10,
                        ),
                        child: Text(
                          'Здесь пока нет уровней',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xfffff9e8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldPicker extends StatelessWidget {
  const _FieldPicker({required this.progress, required this.pack});

  final LevelProgress Function(int) progress;
  final _Shelf pack;

  @override
  Widget build(BuildContext context) {
    return _PickerPage(
      title: pack.title,
      background: pack.background,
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
                          progress: progress(level),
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

  final _Shelf pack;
  final int number;
  final LevelProgress progress;
  Widget _number() {
    final stamp = CeramicStamp('$number', size: number >= 100 ? 20 : 23);
    final silk = pack.art.id == 'silk-fjord';
    if (!silk && pack.art.id != 'amber-forest') return stamp;
    final diameter = number >= 100 ? 42.0 : 37.0;
    return Container(
      width: diameter,
      height: diameter,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.35, -.5),
          radius: .94,
          colors: silk
              ? const [Color(0xfffffff6), Color(0xffeaf8ff), Color(0xffbea4c8)]
              : const [Color(0xfffffff6), Color(0xfffff3d7), Color(0xffebbd79)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x663d1c09),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: stamp,
    );
  }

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
                      '${_art}${pack.shellPrefix}-${progress.name}.webp',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment(0, numberPosition),
                  child: _number(),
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
    this.background,
  });

  final String title;
  final Widget Function(double height) content;
  final AssetImage? background;

  @override
  Widget build(BuildContext context) {
    final background = this.background;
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
          if (background != null)
            Positioned.fill(
              left: -6,
              right: -6,
              top: -6,
              bottom: -6,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Image(image: background, fit: BoxFit.cover),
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
