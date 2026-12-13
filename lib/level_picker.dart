import 'dart:ui' as ui show Image, ImageShader, PictureRecorder;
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
    return Scaffold(
      backgroundColor: const Color(0xff25c4cc),
      body: LayoutBuilder(
        builder: (context, screen) {
          final padding = MediaQuery.paddingOf(context);
          final viewport = screen.deflate(padding);
          final width = viewport.maxWidth.clamp(
            0.0,
            (viewport.maxWidth <= viewport.maxHeight * .58
                    ? viewport.maxWidth
                    : viewport.maxHeight / 2)
                .clamp(320.0, 640.0),
          );
          // Keep the pearl and all three tanks in view. On short displays
          // the empty seabed can fall below the fold.
          final scale = width / 863;
          final vertical = (viewport.maxHeight / 1823).clamp(
            scale,
            scale * 1.16,
          );

          final height = viewport.maxHeight.clamp(
            1560 * scale,
            1823 * vertical,
          );
          final wide = width < screen.maxWidth || height < screen.maxHeight;
          final panoramic = screen.maxWidth >= 1.3 * screen.maxHeight;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (wide)
                Image(
                  image: panoramic
                      ? const AssetImage('${_art}aquariums-wide.webp')
                      : const AssetImage('${_art}aquariums-square.webp'),
                  fit: screen.maxWidth < screen.maxHeight
                      ? BoxFit.cover
                      : BoxFit.fill,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: 1823 * vertical,
                            child: _AquariumArtwork(blend: wide),
                          ),
                          Positioned(
                            left: 12 * scale,
                            top: 35 * vertical,
                            width: 146 * scale,
                            height: 146 * vertical,
                            child: Material(
                              type: MaterialType.transparency,
                              child: Semantics(
                                button: true,
                                label: MaterialLocalizations.of(context)
                                    .backButtonTooltip,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.of(context).maybePop(),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 180 * vertical,
                            left: 0,
                            right: 0,
                            height: 130 * vertical,
                            child: Semantics(
                              header: true,
                              label: 'Выбрать бухту',
                            ),
                          ),
                          for (final pack in LevelPack.values)
                            _Aquarium(
                              pack: pack,
                              scale: scale,
                              vertical: vertical,
                              onTap: () => _openPack(context, pack),
                            ),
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
    );
  }
}

// The mask follows the painted controls in the original 863 × 1823 artwork.
// Keep a soft rim of their own water, without a rectangular edge on the reef.
class _AquariumArtwork extends StatelessWidget {
  const _AquariumArtwork({required this.blend});

  final bool blend;

  static final _mask = _makeMask();

  static ui.Image _makeMask() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    void glow(Rect bounds, double radius, double blur) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bounds, Radius.circular(radius)),
        Paint()
          ..color = const Color(0xffffffff)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }

    glow(Rect.fromCircle(center: Offset(85, 108), radius: 68), 68, 5);
    glow(const Rect.fromLTRB(52, 149, 830, 333), 82, 18);
    glow(const Rect.fromLTRB(40, 310, 823, 1545), 140, 28);
    glow(const Rect.fromLTRB(5, 357, 854, 719), 169, 4);
    glow(const Rect.fromLTRB(6, 739, 856, 1111), 153, 4);
    glow(const Rect.fromLTRB(5, 1132, 857, 1529), 173, 4);
    // The tentacles and headpieces extend beyond the glass.
    glow(const Rect.fromLTRB(21, 331, 290, 733), 80, 4);
    glow(const Rect.fromLTRB(7, 733, 283, 1119), 130, 4);
    glow(const Rect.fromLTRB(7, 1129, 294, 1562), 115, 4);
    // The two sprigs outside the first tank grow from the portrait edges.
    // Leave the continuous reef visible there, up to the curved glass rim.
    final sprigs = Path()
      ..moveTo(0, 207)
      ..lineTo(80, 207)
      ..lineTo(84, 293)
      ..lineTo(118, 311)
      ..lineTo(118, 370)
      ..quadraticBezierTo(37, 394, 0, 480)
      ..close()
      ..moveTo(863, 211)
      ..lineTo(812, 211)
      ..lineTo(803, 292)
      ..lineTo(742, 311)
      ..lineTo(739, 362)
      ..quadraticBezierTo(823, 385, 863, 480)
      ..close();
    canvas.drawPath(
      sprigs,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(863, 1823);
    picture.dispose();
    return image;
  }

  @override
  Widget build(BuildContext context) {
    const art = Image(
      image: AssetImage('${_art}aquariums.webp'),
      fit: BoxFit.fill,
      excludeFromSemantics: true,
    );
    if (!blend) return art;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => ui.ImageShader(
        _mask,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.diagonal3Values(
          bounds.width / 863,
          bounds.height / 1823,
          1,
        ).storage,
      ),
      child: art,
    );
  }
}

class _Aquarium extends StatelessWidget {
  const _Aquarium({
    required this.pack,
    required this.scale,
    required this.vertical,
    required this.onTap,
  });

  final LevelPack pack;
  final double scale;
  final double vertical;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Tank bounds and badge centres in the 863 × 1823 illustration.
    final (top, bottom, x, y) = switch (pack) {
      LevelPack.sandyCove => (336, 731, 593, 601),
      LevelPack.seaGlass => (731, 1122, 600, 983),
      LevelPack.coralGarden => (1122, 1560, 608, 1369),
    };
    final range = '${pack.firstLevel + 1}–${pack.endLevel}';
    return Positioned(
      top: top * vertical,
      height: (bottom - top) * vertical,
      left: 0,
      right: 0,
      child: Semantics(
        button: true,
        label: '${pack.title}. Уровни $range',
        child: ButtonFeedback(
          builder: (states) => Material(
            type: MaterialType.transparency,
            child: InkWell(
              statesController: states,
              onTap: onTap,
              borderRadius: BorderRadius.circular(160 * scale),
              focusColor: const Color(0x55fff0a0),
              child: ExcludeSemantics(
                child: Stack(
                  children: [
                    Positioned(
                      left: (x - 110) * scale,
                      top: (y - top - 34) * vertical,
                      width: 220 * scale,
                      height: 68 * vertical,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(40),
                          border: Border.all(color: const Color(0xfffffff0)),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xfffffff9),
                              Color(0xffb9eeea),
                              Color(0xffeffff5),
                            ],
                          ),
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              range,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 50 * scale,
                                height: 1,
                                color: const Color(0xff03494d),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
