import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

enum GameMode {
  waters('Знакомые воды'),
  depths('Неизведанные глубины');

  const GameMode(this.title);
  final String title;
  GameMode get other => this == waters ? depths : waters;
}

class ModeEmblem extends StatelessWidget {
  const ModeEmblem(this.mode, {super.key, this.size = 50});
  final GameMode mode;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = AssetImage('assets/branding/${mode.name}.webp');
    Widget halo(Color color, double sigma) => ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: Image(image: image, color: color),
    );
    return Semantics(
      label: mode.title,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Transform.translate(
              offset: const Offset(0, 2),
              child: halo(const Color(0xc0123047), 2),
            ),
            halo(const Color(0xfffffff0), 1.2),
            Image(image: image),
          ],
        ),
      ),
    );
  }
}

class ModeSwipe extends StatelessWidget {
  const ModeSwipe({super.key, required this.child, required this.onSwitch});
  final Widget child;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    double distance = 0;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onHorizontalDragStart: (_) => distance = 0,
      onHorizontalDragUpdate: (e) => distance += e.delta.dx,
      onHorizontalDragEnd: (e) {
        if (distance.abs() > 22 || (e.primaryVelocity ?? 0).abs() > 350)
          onSwitch();
      },
      child: child,
    );
  }
}

class ModeSwitch extends StatelessWidget {
  const ModeSwitch(this.mode, this.onSwitch, {super.key, this.compact = false});
  final GameMode mode;
  final VoidCallback onSwitch;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      mode.title,
      maxLines: 1,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w900,
        color: Color(0xff063e43),
        shadows: [
          Shadow(color: Colors.white, blurRadius: 4),
          Shadow(color: Colors.white, offset: Offset(0, 1)),
        ],
      ),
    );
    final symbols = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in GameMode.values)
          SizedBox.square(
            dimension: compact ? 48 : 54,
            child: Center(
              child: item == mode
                  ? ModeEmblem(item, size: compact ? 42 : 50)
                  : const DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: Alignment(-.35, -.45),
                          radius: .91,
                          colors: [
                            Colors.white,
                            Color(0xfffff4de),
                            Color(0xffe8cddb),
                            Color(0xffa0dfe7),
                            Color(0xfffffbd7),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x66173948),
                            offset: Offset(0, 1),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                      child: SizedBox.square(dimension: 15),
                    ),
            ),
          ),
      ],
    );
    return Semantics(
      button: true,
      label: mode.title,
      hint: 'Переключить на «${mode.other.title}»',
      child: InkWell(
        onTap: onSwitch,
        borderRadius: BorderRadius.circular(24),
        child: ExcludeSemantics(
          child: compact
              ? Row(
                  children: [
                    Expanded(
                      child: FittedBox(fit: BoxFit.scaleDown, child: title),
                    ),
                    symbols,
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(fit: BoxFit.scaleDown, child: title),
                    symbols,
                  ],
                ),
        ),
      ),
    );
  }
}
