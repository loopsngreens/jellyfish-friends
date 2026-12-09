part of 'ocean_board.dart';

class _JellySprite extends StatelessWidget {
  const _JellySprite({
    required this.backdrop,
    required this.number,
    required this.free,
    required this.emotion,
    this.index = 0,
    this.seconds,
    this.reduceMotion = false,
    this.extension = 0,
    this.selected = false,
    this.focused = false,
    this.target = false,
    this.mark = false,
  });

  final OceanBackdrop backdrop;
  final int number;
  final int free;
  final JellyEmotion emotion;
  final int index;
  final ValueListenable<double>? seconds;
  final bool reduceMotion;
  final double extension;
  final bool selected;
  final bool focused;
  final bool target;
  final bool mark;

  static const _domeWidth = 96.0;
  static const _domeLeft = 2.0;
  static const _domeTop = 8.0;

  Widget _freeTentacle(int index) {
    final spacing = math.min(.237, .84 / free);
    final position = .5 + (index - (free - 1) / 2) * spacing;
    final mirror = position > .5;
    final baseHeight = (mark ? 43.0 : 37.0) - math.max(0, free - 3) * 1.4;
    final stretch = index == free ~/ 2 ? extension * 10 : 0.0;
    final width = math.min(
      baseHeight * backdrop._tentacleAspect,
      _domeWidth * spacing * .91,
    );
    final root = mirror ? 1 - backdrop._tentacleRoot : backdrop._tentacleRoot;
    return Positioned(
      left: _domeLeft + _domeWidth * position - width * root,
      top:
          _domeTop +
          backdrop._domeHeight * (.865 - (position - .5).abs() * .22),
      width: width,
      height: baseHeight + stretch,
      child: Transform.flip(
        flipX: mirror,
        child: Image(image: backdrop.tentacle, fit: BoxFit.fill),
      ),
    );
  }

  Widget _body() {
    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < free; i++) _freeTentacle(i),
        Positioned(
          top: _domeTop,
          left: _domeLeft,
          width: _domeWidth,
          height: backdrop._domeHeight,
          child: Image(image: backdrop.dome, fit: BoxFit.fill),
        ),
      ],
    );
    final clock = seconds;
    if (clock == null || reduceMotion) return body;
    return AnimatedBuilder(
      animation: clock,
      child: body,
      builder: (context, child) {
        final cycle = 4.8 + (index % 4) * .39;
        final sway = math.sin(
          2 * math.pi * (clock.value / cycle + index * .231),
        );
        return Transform.translate(
          offset: Offset(sway * 1.2, sway * 1.6),
          child: Transform.rotate(angle: sway * .027, child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final faceWidth = mark ? 46.0 : 43.0;
    final facePosition = backdrop == OceanBackdrop.coralGarden ? .62 : .55;
    return ExcludeSemantics(
      child: FittedBox(
        child: RepaintBoundary(
          child: SizedBox.square(
            dimension: 100,
            child: CustomPaint(
              painter: selected
                  ? _JellyEffects(
                      backdrop,
                      index,
                      seconds,
                      reduceMotion,
                      isGlow: true,
                    )
                  : null,
              foregroundPainter: target
                  ? _JellyEffects(
                      backdrop,
                      index,
                      seconds,
                      reduceMotion,
                      isGlow: false,
                    )
                  : null,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  _body(),
                  if (!mark)
                    Positioned(
                      top: 13,
                      left: _domeLeft + _domeWidth * backdrop._numberX - 26,
                      width: 52,
                      child: Transform.rotate(
                        angle: -.105,
                        child: Text(
                          '$number',
                          textAlign: TextAlign.center,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: Color(0xff30473f),
                            fontFamily: 'Bree Serif',
                            fontSize: 39,
                            height: 1,
                            shadows: [
                              Shadow(
                                color: Color(0xbff4fff2),
                                offset: Offset(.7, 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top:
                        _domeTop +
                        backdrop._domeHeight * (mark ? .40 : facePosition),
                    left:
                        _domeLeft +
                        _domeWidth * backdrop._faceX -
                        faceWidth / 2,
                    width: faceWidth,
                    height: mark ? 34 : 26,
                    child: CustomPaint(painter: _JellyFacePainter(emotion)),
                  ),
                  if (focused)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xff235e58),
                            width: 3,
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
    );
  }
}

class _JellyEffects extends CustomPainter {
  _JellyEffects(
    this.backdrop,
    this.index,
    this.seconds,
    this.reduceMotion, {
    required this.isGlow,
  }) : super(repaint: reduceMotion ? null : seconds);

  final OceanBackdrop backdrop;
  final int index;
  final ValueListenable<double>? seconds;
  final bool reduceMotion;
  final bool isGlow;

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduceMotion ? 0.0 : seconds?.value ?? 0;
    final color = backdrop._glow;
    if (isGlow) {
      final breath = .5 + .5 * math.sin(t * 2 * math.pi / 4.6);
      final opacity = 2 * (.31 + .12 * breath);
      canvas.drawOval(
        const Rect.fromLTWH(-18, -17, 136, 117),
        Paint()
          ..shader = RadialGradient(
            radius: .49 + .025 * breath,
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * .76),
              color.withValues(alpha: 0),
            ],
            stops: const [0, .63, 1],
          ).createShader(const Rect.fromLTWH(-18, -17, 136, 117)),
      );
      return;
    }

    for (var i = 0; i < 2; i++) {
      final progress = reduceMotion
          ? .30 + i * .39
          : (t / (3.1 + (index % 3) * .22) + index * .143 + i * .51) % 1;
      final radius = (i == 0 ? 8.6 : 5.6) * (.91 + progress * .19);
      final center = Offset(
        77 + i * 10.5 + math.sin(progress * math.pi * 1.35 + i) * 8.2,
        30 - progress * 47.5,
      );
      final opacity = reduceMotion
          ? .65
          : math.pow(math.sin(math.pi * progress), .62).toDouble() * .86;
      _bubble(canvas, center, radius, color, opacity);
    }
  }

  void _bubble(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
  ) {
    final aura = Rect.fromCircle(center: center, radius: radius * 1.65);
    canvas.drawCircle(
      center,
      aura.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: opacity * .54),
            color.withValues(alpha: 0),
          ],
        ).createShader(aura),
    );
    final lens = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.33, -.48),
          radius: .72,
          colors: [
            const Color(0xfffaffff).withValues(alpha: opacity),
            color.withValues(alpha: opacity * .8),
            color.withValues(alpha: opacity * .33),
            color.withValues(alpha: opacity * .87),
          ],
          stops: const [0, .24, .64, 1],
        ).createShader(lens),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = backdrop._bubbleEdge.withValues(alpha: opacity * .84),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center - Offset(radius * .29, radius * .37),
        width: radius * .40,
        height: radius * .25,
      ),
      Paint()..color = const Color(0xfffaffff).withValues(alpha: opacity * .90),
    );
  }

  @override
  bool shouldRepaint(covariant _JellyEffects oldDelegate) =>
      backdrop != oldDelegate.backdrop ||
      index != oldDelegate.index ||
      seconds != oldDelegate.seconds ||
      reduceMotion != oldDelegate.reduceMotion ||
      isGlow != oldDelegate.isGlow;
}

class _JellyFacePainter extends CustomPainter {
  const _JellyFacePainter(this.emotion);

  final JellyEmotion emotion;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height * .39);
    canvas.scale(size.width / 43, size.height / 26);
    final fill = Paint()..color = const Color(0xff173b49);
    final stroke = Paint()
      ..color = fill.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.25
      ..strokeCap = StrokeCap.round;
    for (final eye in const [-10.3, 10.3]) {
      if (emotion == JellyEmotion.joyful) {
        canvas.drawPath(
          Path()
            ..moveTo(eye - 3.3, 1)
            ..quadraticBezierTo(eye, -5, eye + 3.3, 1),
          stroke,
        );
      } else {
        final raised = emotion == JellyEmotion.confused && eye > 0;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(eye, raised ? -2 : 0),
            width: 4.6,
            height: 6.2,
          ),
          fill,
        );
        if (raised) {
          canvas.drawLine(
            Offset(eye - 3.5, -6),
            Offset(eye + 3.1, -7.5),
            stroke,
          );
        }
      }
    }
    final mouth = Path()..moveTo(-5.8, 6);
    switch (emotion) {
      case JellyEmotion.sad:
        mouth.quadraticBezierTo(0, 1, 5.8, 6);
      case JellyEmotion.calm:
        mouth.quadraticBezierTo(0, 10, 5.8, 6);
      case JellyEmotion.joyful:
        mouth.quadraticBezierTo(0, 15, 5.8, 6);
      case JellyEmotion.confused:
        mouth.quadraticBezierTo(-1, 10, 5.8, 4);
    }
    if (emotion == JellyEmotion.joyful) {
      canvas.drawPath(mouth..close(), fill);
    } else {
      canvas.drawPath(mouth, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _JellyFacePainter oldDelegate) =>
      emotion != oldDelegate.emotion;
}
