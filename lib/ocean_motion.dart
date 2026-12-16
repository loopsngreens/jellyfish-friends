part of 'ocean_board.dart';

class _TentacleTexture {
  _TentacleTexture(this.image)
    : shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        _identity,
        filterQuality: FilterQuality.low,
      );

  static final _identity = Matrix4.identity().storage;
  final ui.Image image;
  final ui.ImageShader shader;

  void paint(
    Canvas canvas,
    List<Offset> positions,
    List<Offset> texture, {
    ({Offset offset, Color color})? shadow,
  }) {
    final mesh = ui.Vertices(
      ui.VertexMode.triangleStrip,
      positions,
      textureCoordinates: texture,
    );
    final brush = Paint()..shader = shader;
    if (shadow != null) {
      canvas.save();
      canvas.translate(shadow.offset.dx, shadow.offset.dy);
      brush.colorFilter = ColorFilter.mode(shadow.color, BlendMode.srcIn);
      canvas.drawVertices(mesh, BlendMode.srcOver, brush);
      canvas.restore();
      brush.colorFilter = null;
    }
    canvas.drawVertices(mesh, BlendMode.srcOver, brush);
    mesh.dispose();
  }
}

class _FreeTentacleSlot {
  static int toward(int free, Offset axis) => axis.dx > 0
      ? free - 1
      : axis.dx < 0 || axis.dy < 0
      ? 0
      : free ~/ 2;

  factory _FreeTentacleSlot(
    OceanBackdrop backdrop,
    int free,
    int index, {
    int down = 0,
    bool mark = false,
  }) {
    var spacing = math.min(.237, .84 / free);
    var position = .5 + (index - (free - 1) / 2) * spacing;
    if (down > 0) {
      // Keep the middle clear even with an odd number of free tentacles.
      final leftCount = (free + 1) ~/ 2;
      final left = index < leftCount;
      final count = left ? leftCount : free - leftCount;
      final fromCenter = left ? leftCount - 1 - index : index - leftCount;
      final inner = down == 1 ? .125 : .199;
      final offset = count == 1
          ? (down == 1 ? .235 : .28)
          : inner + fromCenter * (.412 - inner) / (count - 1);
      position = .5 + (left ? -offset : offset);
      if (count > 1) {
        spacing = math.min(spacing, (.412 - inner) / (count - 1));
      }
    }
    final height = (mark ? 43.0 : 37.0) - math.max(0, free - 3) * 1.4;
    final width = math.min(
      height * backdrop._tentacleAspect,
      _JellySprite._domeWidth * spacing * .91,
    );
    return _FreeTentacleSlot._(
      Offset(
        _JellySprite._domeLeft + _JellySprite._domeWidth * position,
        _JellySprite._domeTop +
            backdrop._domeHeight * (.865 - (position - .5).abs() * .22),
      ),
      Size(width, height),
      position > .5,
    );
  }

  const _FreeTentacleSlot._(this.root, this.size, this.mirror);

  final Offset root;
  final Size size;
  final bool mirror;
}

class _JellySprite extends StatelessWidget {
  const _JellySprite({
    this.hero,
    this.starGoal,
    this.starFriends = 0,
    required this.backdrop,
    required this.number,
    required this.free,
    required this.emotion,
    this.down = 0,
    this.index = 0,
    this.seconds,
    this.blink,
    this.sharedSwayAt,
    this.reduceMotion = false,
    this.extension = 0,
    this.retractingSlot,
    this.tentacleTexture,
    this.selected = false,
    this.focused = false,
    this.target = false,
    this.mark = false,
  });

  final OceanBackdrop backdrop;
  final int number;
  final Feature? hero;
  final int? starGoal;
  final int starFriends;
  final int free;
  final int down;
  final JellyEmotion emotion;
  final int index;
  final ValueListenable<double>? seconds;
  final ValueListenable<_Blink?>? blink;
  final double? sharedSwayAt;
  final bool reduceMotion;
  final double extension;
  final int? retractingSlot;
  final _TentacleTexture? tentacleTexture;
  final bool selected;
  final bool focused;
  final bool target;
  final bool mark;

  static const _domeWidth = 96.0;
  static const _domeLeft = 2.0;
  static const _domeTop = 8.0;

  Widget _freeTentacle(int index) {
    final slot = _FreeTentacleSlot(
      backdrop,
      free,
      index,
      down: down,
      mark: mark,
    );
    final compact = number >= 5;
    final anchor = compact
        ? switch (backdrop) {
            OceanBackdrop.sunnyCove => .63,
            OceanBackdrop.seaGlass => .57,
            OceanBackdrop.coralGarden => .65,
          }
        : backdrop._tentacleRoot;
    final root = slot.mirror ? 1 - anchor : anchor;
    final width = compact
        ? math.min(
            slot.size.width * 1.05,
            backdrop == OceanBackdrop.coralGarden ? 15.0 : 17.0,
          )
        : slot.size.width;
    final texture = tentacleTexture;
    final reaches = index == free ~/ 2 && extension > 0;
    Widget arm;
    if (compact) {
      // Keep the tip at its natural aspect ratio and hide excess stem under the dome.
      arm = Image(
        image: backdrop.compactTentacle,
        fit: BoxFit.fitWidth,
        alignment: Alignment.bottomCenter,
      );
      if (reaches) {
        arm = Transform.rotate(
          alignment: Alignment.topCenter,
          angle: -.13 * extension,
          child: Transform.scale(
            alignment: Alignment.topCenter,
            scaleX: 1,
            scaleY: 1 + 10 * extension / slot.size.height,
            child: arm,
          ),
        );
      }
    } else if (reaches && texture != null) {
      arm = CustomPaint(
        painter: _TentacleReachPainter(backdrop, texture, extension),
      );
    } else {
      arm = Image(image: backdrop.tentacle, fit: BoxFit.fill);
    }
    return AnimatedPositioned(
      key: ValueKey(index < (free + 1) ~/ 2 ? index : index - free),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      left: slot.root.dx - width * root,
      top: slot.root.dy,
      width: width,
      height: slot.size.height,
      child: Transform.flip(flipX: slot.mirror, child: arm),
    );
  }

  Widget _body() {
    final style = backdrop._faceStyle;
    // Full-width artwork includes its own margins from the top of the dome.
    final facePosition = switch (style) {
      _ when style.size.width == 100 => 0.0,
      _JellyFaceStyle.paper => .32,
      _ => .40,
    };
    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < free; i++)
          if (i != retractingSlot) _freeTentacle(i),
        Positioned(
          top: _domeTop,
          left: _domeLeft,
          width: _domeWidth,
          height: backdrop._domeHeight,
          child: Image(image: backdrop.dome, fit: BoxFit.fill),
        ),
        Positioned(
          top: _domeTop + backdrop._domeHeight * facePosition,
          left: _domeLeft + _domeWidth * backdrop._faceX - style.size.width / 2,
          width: style.size.width,
          height: style.size.height,
          child: _JellyFace(
            style: style,
            emotion: emotion,
            index: index,
            blink: reduceMotion ? null : blink,
          ),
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
        final start = sharedSwayAt;
        final phase = start == null
            ? 1.0
            : ((clock.value - start) / .70).clamp(0.0, 1.0);
        final sharedSway = math.sin(phase * 2 * math.pi) * (1 - phase);
        return Transform.translate(
          offset: Offset(
            sway * 1.2 + sharedSway * 2.0,
            sway * 1.6 + sharedSway * 8.7,
          ),
          child: Transform.rotate(
            angle: sway * .027 - sharedSway * .066,
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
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
                  if (starGoal != null)
                    GardenStar(goal: starGoal!, friends: starFriends)
                  else if (hero != null)
                    Image.asset(
                      backdrop == OceanBackdrop.coralGarden
                          ? hero!.gardenAsset
                          : hero!.sprite(emotion),
                      gaplessPlayback: true,
                    )
                  else
                    _body(),
                  if (number == 0)
                    Positioned(
                      top: 0,
                      right: -4,
                      width: 46,
                      height: 46,
                      child: Image.asset(Feature.shell.asset),
                    )
                  else if (!mark && hero == null)
                    Positioned(
                      top: 7,
                      right: 1,
                      width: 32,
                      height: 32,
                      child: _PearlToken(number),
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

class _JellyFace extends StatelessWidget {
  const _JellyFace({
    required this.style,
    required this.emotion,
    required this.index,
    this.blink,
  });

  final _JellyFaceStyle style;
  final JellyEmotion emotion;
  final int index;
  final ValueListenable<_Blink?>? blink;

  // Eye bounds in the original face sprites. Only those regions compress.
  (double, Rect, Rect)? get _eyeBounds => switch ((style, emotion)) {
    (_JellyFaceStyle.ceramic, JellyEmotion.sad) => (
      300,
      const Rect.fromLTRB(93, 169, 175, 245),
      const Rect.fromLTRB(226, 169, 303, 245),
    ),
    (_JellyFaceStyle.ceramic, JellyEmotion.calm) => (
      300,
      const Rect.fromLTRB(90, 161, 178, 237),
      const Rect.fromLTRB(224, 162, 309, 237),
    ),
    (_JellyFaceStyle.ceramic, JellyEmotion.confused) => (
      300,
      const Rect.fromLTRB(95, 182, 185, 243),
      const Rect.fromLTRB(226, 157, 299, 239),
    ),
    (_JellyFaceStyle.lagoon, JellyEmotion.sad) => (
      300,
      const Rect.fromLTRB(87, 147, 181, 222),
      const Rect.fromLTRB(232, 147, 325, 221),
    ),
    (_JellyFaceStyle.lagoon, JellyEmotion.calm) => (
      300,
      const Rect.fromLTRB(75, 138, 177, 215),
      const Rect.fromLTRB(232, 137, 333, 216),
    ),
    (_JellyFaceStyle.lagoon, JellyEmotion.confused) => (
      300,
      const Rect.fromLTRB(87, 141, 182, 219),
      const Rect.fromLTRB(230, 157, 326, 218),
    ),
    (_JellyFaceStyle.puppet, JellyEmotion.calm) => (
      123,
      const Rect.fromLTRB(4, 34, 77, 98),
      const Rect.fromLTRB(115, 34, 187, 98),
    ),
    (_JellyFaceStyle.puppet, JellyEmotion.sad) => (
      126,
      const Rect.fromLTRB(5, 40, 74, 106),
      const Rect.fromLTRB(117, 41, 183, 106),
    ),
    (_JellyFaceStyle.puppet, JellyEmotion.confused) => (
      133,
      const Rect.fromLTRB(1, 52, 82, 110),
      const Rect.fromLTRB(119, 34, 187, 105),
    ),
    (_JellyFaceStyle.glass, JellyEmotion.calm) => (
      100,
      const Rect.fromLTRB(6, 24, 83, 72),
      const Rect.fromLTRB(109, 24, 187, 73),
    ),
    (_JellyFaceStyle.glass, JellyEmotion.sad) => (
      115,
      const Rect.fromLTRB(9, 36, 83, 91),
      const Rect.fromLTRB(111, 36, 183, 86),
    ),
    (_JellyFaceStyle.glass, JellyEmotion.confused) => (
      113,
      const Rect.fromLTRB(9, 28, 84, 85),
      const Rect.fromLTRB(108, 40, 189, 85),
    ),
    (_JellyFaceStyle.paper, JellyEmotion.calm) => (
      107,
      const Rect.fromLTRB(8, 26, 74, 70),
      const Rect.fromLTRB(109, 26, 175, 69),
    ),
    (_JellyFaceStyle.paper, JellyEmotion.sad) => (
      117,
      const Rect.fromLTRB(5, 35, 70, 81),
      const Rect.fromLTRB(112, 35, 179, 78),
    ),
    (_JellyFaceStyle.paper, JellyEmotion.confused) => (
      131,
      const Rect.fromLTRB(15, 33, 75, 83),
      const Rect.fromLTRB(110, 48, 174, 84),
    ),
    (_JellyFaceStyle.paper, JellyEmotion.joyful) => (
      132,
      const Rect.fromLTRB(16, 37, 73, 82),
      const Rect.fromLTRB(109, 31, 174, 69),
    ),
    (_JellyFaceStyle.honey, JellyEmotion.sad || JellyEmotion.calm) => (
      288,
      const Rect.fromLTRB(62, 106, 194, 168),
      const Rect.fromLTRB(206, 106, 338, 168),
    ),
    (_JellyFaceStyle.honey, JellyEmotion.confused) => (
      288,
      const Rect.fromLTRB(62, 109, 194, 168),
      const Rect.fromLTRB(206, 106, 338, 168),
    ),
    // These sprites already have closed eyes.
    (_, JellyEmotion.joyful) => null,
  };

  @override
  Widget build(BuildContext context) {
    final art = Image(
      image: style.image(emotion),
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    final animation = blink;
    final bounds = _eyeBounds;
    if (animation == null || bounds == null) return art;

    final (height, left, right) = bounds;
    final size = style.size;
    final width = size.width == 100 ? 400.0 : 190.0;
    final scale = math.min(size.width / width, size.height / height);
    final origin = Offset(
      (size.width - width * scale) / 2,
      (size.height - height * scale) / 2,
    );
    final eyes = [
      for (final eye in [left, right])
        Rect.fromPoints(
          origin + eye.topLeft * scale,
          origin + eye.bottomRight * scale,
        ),
    ];
    return ValueListenableBuilder<_Blink?>(
      valueListenable: animation,
      child: art,
      builder: (context, frame, child) {
        if (frame == null || frame.index != index) return child!;
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipPath(clipper: _EyeClip(eyes, outside: true), child: child),
            for (final eye in eyes)
              Transform.scale(
                scaleY: frame.openness,
                alignment: Alignment(0, 2 * eye.center.dy / size.height - 1),
                child: ClipPath(clipper: _EyeClip([eye]), child: child),
              ),
          ],
        );
      },
    );
  }
}

class _EyeClip extends CustomClipper<Path> {
  const _EyeClip(this.eyes, {this.outside = false});

  final List<Rect> eyes;
  final bool outside;

  @override
  Path getClip(Size size) {
    final path = Path()..fillType = PathFillType.evenOdd;
    if (outside) path.addRect(Offset.zero & size);
    for (final eye in eyes) {
      path.addRect(eye);
    }
    return path;
  }

  @override
  bool shouldReclip(_EyeClip oldClipper) =>
      outside != oldClipper.outside || eyes != oldClipper.eyes;
}

class _TentacleReachPainter extends CustomPainter {
  const _TentacleReachPainter(this.backdrop, this.tentacle, this.extension);

  final OceanBackdrop backdrop;
  final _TentacleTexture tentacle;
  final double extension;

  @override
  void paint(Canvas canvas, Size size) {
    // Horizontal centers sampled from the painted curl, from root to tip.
    final centers = switch (backdrop) {
      OceanBackdrop.sunnyCove => const [.70, .74, .76, .51, .43, .39],
      OceanBackdrop.seaGlass => const [.61, .61, .58, .49, .50, .49],
      OceanBackdrop.coralGarden => const [.68, .72, .42, .35, .79, .80],
    };
    const rows = 15;
    final positions = <Offset>[];
    final texture = <Offset>[];
    for (var row = 0; row <= rows; row++) {
      final fraction = row / rows;
      final sample = fraction * (centers.length - 1);
      final next = math.min(sample.floor() + 1, centers.length - 1);
      final center =
          centers[sample.floor()] +
          (centers[next] - centers[sample.floor()]) * (sample % 1);
      final tail = math.sin(math.pi * .6 * fraction);
      final wave = math.sin(math.pi * extension - fraction * 2.2);
      final straightening = (centers.first - center) * extension * .84;
      final sway = tail * extension * (.17 * wave + .16);
      final x = size.width * (straightening + sway);
      final y = size.height * fraction + 10 * extension * fraction * fraction;
      final sourceY = tentacle.image.height * fraction;
      positions.addAll([Offset(x, y), Offset(x + size.width, y)]);
      texture.addAll([
        Offset(0, sourceY),
        Offset(tentacle.image.width.toDouble(), sourceY),
      ]);
    }
    tentacle.paint(canvas, positions, texture);
  }

  @override
  bool shouldRepaint(covariant _TentacleReachPainter oldDelegate) =>
      oldDelegate.backdrop != backdrop ||
      oldDelegate.tentacle != tentacle ||
      oldDelegate.extension != extension;
}

class _PearlToken extends StatelessWidget {
  const _PearlToken(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-.32, -.48),
          radius: .88,
          colors: [Color(0xfffff9e9), Color(0xffeef8ed), Color(0xffa4c6bf)],
          stops: [0, .48, 1],
        ),
        border: Border.all(color: const Color(0xfff9fff0), width: .85),
        boxShadow: const [
          BoxShadow(
            color: Color(0x52345b53),
            offset: Offset(0, 1.2),
            blurRadius: 2,
          ),
        ],
      ),
      child: Center(child: CeramicStamp('$number', size: 25)),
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
      final bounds = Rect.fromCenter(
        center: const Offset(50, 42),
        width: 192,
        height: 166,
      );
      canvas.drawOval(
        bounds,
        Paint()
          ..shader = RadialGradient(
            radius: .52 + .025 * breath,
            colors: [
              color.withValues(alpha: .95 + .05 * breath),
              color.withValues(alpha: .57 + .14 * breath),
              color.withValues(alpha: 0),
            ],
            stops: const [0, .48, 1],
          ).createShader(bounds),
      );
      return;
    }

    for (var i = 0; i < 2; i++) {
      final progress = reduceMotion
          ? .30 + i * .39
          : (t / (3.1 + (index % 3) * .22) + index * .143 + i * .51) % 1;
      final radius = (i == 0 ? 8.6 : 5.6) * (.91 + progress * .19);
      final center = Offset(
        37 + i * 10 + math.sin(progress * math.pi * 1.35 + i) * 8.2,
        15 - progress * 42,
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
    final aura = Rect.fromCircle(center: center, radius: radius * 1.82);
    canvas.drawCircle(
      center,
      aura.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: math.min(1, opacity * 1.08)),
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
