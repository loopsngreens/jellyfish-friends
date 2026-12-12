part of 'ocean_board.dart';

const _contactProgress = .81;

int _bridgeLane(int index, int count) => count == 1 ? 0 : (index == 0 ? -1 : 1);

typedef _ArmLayout = ({int free, int down});
typedef _ArmLayouts = ({_ArmLayout first, _ArmLayout second});

class _BridgeTransition extends StatefulWidget {
  const _BridgeTransition({
    super.key,
    required this.backdrop,
    required this.grid,
    required this.first,
    required this.second,
    required this.strand,
    required this.lane,
    required this.play,
    required this.animate,
    required this.texture,
    required this.onContact,
    this.formationSlots,
    this.retraction,
    this.onRetracted,
  });

  final OceanBackdrop backdrop;
  final _Grid grid;
  final Jellyfish first;
  final Jellyfish second;
  final BridgeStrand strand;
  final int lane;
  final bool play;
  final bool animate;
  final _TentacleTexture? texture;
  final VoidCallback onContact;
  final _ArmLayouts? formationSlots;
  final _ArmLayouts? retraction;
  final VoidCallback? onRetracted;

  @override
  State<_BridgeTransition> createState() => _BridgeTransitionState();
}

class _BridgeTransitionState extends State<_BridgeTransition>
    with SingleTickerProviderStateMixin {
  bool _waitingForContact = false;
  _ArmLayouts? _formationSlots;
  late final _progress =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 710),
          reverseDuration: const Duration(milliseconds: 500),
        )
        ..addListener(_notifyContact)
        ..addStatusListener((status) {
          final onRetracted = widget.onRetracted;
          if (status == AnimationStatus.dismissed && onRetracted != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => onRetracted());
          }
        });

  void _notifyContact() {
    if (!_waitingForContact || _progress.value < _contactProgress) return;
    _waitingForContact = false;
    widget.onContact();
  }

  void _startFormation() {
    _formationSlots = widget.formationSlots;
    _waitingForContact = true;
    _progress.forward();
    if (_progress.value >= _contactProgress) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyContact();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.play && widget.animate && widget.retraction == null) {
      _startFormation();
    } else {
      _progress.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant _BridgeTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.animate) {
      _waitingForContact = false;
      _progress.value = 1;
    } else if (oldWidget.retraction != null && widget.retraction == null) {
      if (widget.play) {
        _startFormation();
      } else {
        _waitingForContact = false;
        _progress.value = 1;
      }
    } else if (oldWidget.retraction == null && widget.retraction != null) {
      _waitingForContact = false;
      _progress.reverse();
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.lane.toDouble()),
      duration: widget.animate
          ? const Duration(milliseconds: 160)
          : Duration.zero,
      curve: Curves.easeOut,
      builder: (context, offset, child) => AnimatedBuilder(
        animation: _progress,
        builder: (context, child) => CustomPaint(
          painter: _BridgePainter(
            backdrop: widget.backdrop,
            grid: widget.grid,
            first: widget.first,
            second: widget.second,
            strand: widget.strand,
            lane: widget.animate ? offset : widget.lane.toDouble(),
            progress: _progress.value,
            texture: widget.texture,
            slots: widget.retraction ?? _formationSlots,
          ),
        ),
      ),
    );
  }
}

double _smoothStep(double start, double end, double value) {
  final t = ((value - start) / (end - start)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

class _BridgePainter extends CustomPainter {
  const _BridgePainter({
    required this.backdrop,
    required this.grid,
    required this.first,
    required this.second,
    required this.strand,
    required this.lane,
    required this.progress,
    required this.texture,
    this.slots,
  });

  final OceanBackdrop backdrop;
  final _Grid grid;
  final Jellyfish first;
  final Jellyfish second;
  final BridgeStrand strand;
  final double lane;
  final double progress;
  final _TentacleTexture? texture;
  final _ArmLayouts? slots;

  @override
  void paint(Canvas canvas, Size size) {
    final firstCenter = grid.at(first.column, first.row);
    final secondCenter = grid.at(second.column, second.row);
    final draw = _LinkDrawing.forLink(
      backdrop,
      grid,
      firstCenter,
      secondCenter,
      lane,
      progress,
    );
    if (draw == null) return;
    draw.arm(
      canvas,
      texture,
      firstCenter,
      draw.axis,
      slots?.first ?? (free: strand.firstFree, down: 0),
      progress,
      leading: true,
    );
    draw.arm(
      canvas,
      texture,
      secondCenter,
      -draw.axis,
      slots?.second ?? (free: strand.secondFree, down: 0),
      progress,
      leading: false,
    );

    final gleam =
        _smoothStep(_contactProgress - .02, .84, progress) *
        (1 - _smoothStep(.85, .99, progress));
    if (gleam > 0) {
      final radius = draw.width * (.58 + .50 * draw.settle);
      final light = Rect.fromCircle(center: draw.joint, radius: radius);
      canvas.drawCircle(
        draw.joint,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              backdrop._glow.withValues(alpha: .82 * gleam),
              backdrop._glow.withValues(alpha: 0),
            ],
          ).createShader(light),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BridgePainter oldDelegate) =>
      oldDelegate.backdrop != backdrop ||
      oldDelegate.grid.size != grid.size ||
      oldDelegate.grid.stepY != grid.stepY ||
      oldDelegate.grid.jellySize != grid.jellySize ||
      oldDelegate.grid.verticalOffset != grid.verticalOffset ||
      oldDelegate.first != first ||
      oldDelegate.second != second ||
      oldDelegate.strand != strand ||
      oldDelegate.lane != lane ||
      oldDelegate.progress != progress ||
      oldDelegate.slots != slots ||
      oldDelegate.texture != texture;
}

class _LinkDrawing {
  const _LinkDrawing({
    required this.backdrop,
    required this.axis,
    required this.joint,
    required this.normal,
    required this.width,
    required this.unit,
    required this.gap,
    required this.laneOffset,
    required this.settle,
    required this.curl,
  });

  static _LinkDrawing? forLink(
    OceanBackdrop backdrop,
    _Grid grid,
    Offset first,
    Offset second,
    double lane,
    double progress,
  ) {
    final delta = second - first;
    final unit = grid.jellySize;
    final distance = delta.distance;
    if (unit <= 0 || distance <= 0) return null;
    final axis = delta / distance;
    final normal = axis.dx == 0 ? const Offset(1, 0) : const Offset(0, 1);
    final width = grid.bridgeWidth;
    final gap = math.max(0.0, distance - unit);
    final laneOffset = normal * (lane * width * 1.32);
    final bias = .5 + .075 * (gap / unit).clamp(0.0, 1.0);
    return _LinkDrawing(
      backdrop: backdrop,
      axis: axis,
      joint: first + delta * bias + laneOffset,
      normal: normal,
      width: width,
      unit: unit,
      gap: gap,
      laneOffset: laneOffset,
      settle: _smoothStep(.80, 1, progress),
      curl:
          (1 - lane.abs().clamp(0.0, 1.0) * .51) *
          (gap / (width * 3.8)).clamp(.58, 1.0),
    );
  }

  final OceanBackdrop backdrop;
  final Offset axis;
  final Offset joint;
  final Offset normal;
  final double width;
  final double unit;
  final double gap;
  final Offset laneOffset;
  final double settle;
  final double curl;

  void arm(
    Canvas canvas,
    _TentacleTexture? artwork,
    Offset center,
    Offset axis,
    _ArmLayout layout,
    double progress, {
    required bool leading,
  }) {
    final index = _FreeTentacleSlot.toward(layout.free, axis);
    final slot = _FreeTentacleSlot(
      backdrop,
      layout.free,
      index,
      down: layout.down,
    );
    final scale = unit / 100;
    final origin = center + (slot.root - const Offset(50, 50)) * scale;
    final turn = _smoothStep(leading ? 0 : .14, leading ? .24 : .42, progress);
    final reach = _smoothStep(leading ? .04 : .20, _contactProgress, progress);
    final side = leading ? 1.0 : -1.0;
    // Once extended, both lanes follow the same route with separate offsets.
    // The real free slot only determines where this particular pull begins.
    final neck = Offset.lerp(
      origin,
      _socket(center, axis),
      _smoothStep(.08, .69, reach),
    )!;
    final path = _route(center, neck, axis, side, reach);
    final metric = path.computeMetrics().first;
    final initial = math.min(metric.length * .54, slot.size.height * scale);
    final visible = initial + (metric.length - initial) * reach;
    if (artwork == null) {
      if (progress > 0) _paintFallback(canvas, metric.extractPath(0, visible));
      return;
    }
    _paintRibbon(
      canvas,
      artwork,
      metric,
      visible,
      slot,
      origin,
      axis,
      scale,
      turn,
      reach,
    );
  }

  Offset _socket(Offset center, Offset axis) {
    final socket = axis.dx != 0
        ? Offset(axis.dx * unit * .24, unit * .20)
        : Offset(axis.dy < 0 ? -unit * .23 : 0, unit * .22);
    return center + socket + laneOffset * .52;
  }

  Path connectedArm(Offset center, {required bool leading}) {
    final direction = leading ? axis : -axis;
    return _route(
      center,
      _socket(center, direction),
      direction,
      leading ? 1 : -1,
      1,
    );
  }

  Path _route(
    Offset center,
    Offset origin,
    Offset axis,
    double side,
    double reach,
  ) {
    final path = Path()..moveTo(origin.dx, origin.dy);
    final room = math.min(width * 2.45, gap * .235);
    final entry = joint - axis * room;
    final swing = math.sin(math.pi * reach) * width * curl;

    if (axis.dy < 0) {
      // The upward arm stays behind the face and emerges beside the bell.
      final flank =
          center + Offset(-unit * .31, -unit * .37) + laneOffset * .62;
      _cubic(
        path,
        center + Offset(-unit * .57, unit * .23) + laneOffset * .52,
        center + Offset(-unit * .49, -unit * .19) + laneOffset * .57,
        flank,
      );
      _cubic(
        path,
        center + Offset(-unit * .17, -unit * .50) + laneOffset * .76,
        entry - axis * width * .70,
        entry,
      );
    } else {
      final startBend = axis.dx != 0 ? const Offset(0, 1) : normal * side * .43;
      _cubic(
        path,
        origin + axis * (unit * .18) + startBend * (width * .85 + swing),
        entry - axis * (width * 1.28),
        entry,
      );
    }

    final tip = switch (backdrop) {
      OceanBackdrop.sunnyCove => joint + axis * (width * .98),
      OceanBackdrop.seaGlass => joint + axis * (width * 1.35),
      OceanBackdrop.coralGarden => joint + axis * (width * .96),
    };
    switch (backdrop) {
      case OceanBackdrop.sunnyCove:
        final bend = (1 - settle) * width * .58 * side * curl;
        _cubic(path, entry + axis * (room * .56), joint + normal * bend, tip);
      case OceanBackdrop.seaGlass:
        final splay = width * (.15 + .22 * (1 - settle)) * side * curl;
        _cubic(
          path,
          entry + axis * (room * .72),
          joint + normal * splay,
          tip + normal * splay,
        );
      case OceanBackdrop.coralGarden:
        final bend = width * (1.12 - .24 * settle) * side * curl;
        _cubic(
          path,
          entry + axis * (room * .61),
          joint - axis * (width * .48) + normal * bend,
          joint + axis * (width * .36) + normal * bend * .69,
        );
        _cubic(
          path,
          tip + normal * bend * .68,
          tip + axis * (width * .47),
          tip - normal * bend * .40,
        );
    }
    return path;
  }

  static void _cubic(Path path, Offset a, Offset b, Offset end) {
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
  }

  void _paintRibbon(
    Canvas canvas,
    _TentacleTexture artwork,
    ui.PathMetric metric,
    double visible,
    _FreeTentacleSlot slot,
    Offset origin,
    Offset axis,
    double scale,
    double turn,
    double reach,
  ) {
    final rows = _TextureSection.forBackdrop(backdrop);
    final positions = <Offset>[];
    final source = <Offset>[];
    final mirror = slot.mirror ? -1.0 : 1.0;
    final turnDirection = axis.dx != 0 ? -axis.dx : (axis.dy < 0 ? 1.0 : 0.0);
    final angle = turnDirection * .55 * turn;
    final cosine = math.cos(angle);
    final sine = math.sin(angle);
    final ribbonWidth =
        width *
        switch (backdrop) {
          OceanBackdrop.sunnyCove => 3.28,
          OceanBackdrop.seaGlass => 1.48,
          OceanBackdrop.coralGarden => 1.54,
        };
    final reserveTip = backdrop != OceanBackdrop.sunnyCove;
    final tipLength = math.min(visible * .39, width * 2.3);
    for (final (index, row) in rows.indexed) {
      final t = index / (rows.length - 1);
      final opens = _smoothStep(
        backdrop == OceanBackdrop.sunnyCove ? .17 * (1 - t) : .04,
        backdrop == OceanBackdrop.sunnyCove ? .79 - .21 * t : .58,
        reach,
      );
      final distance = !reserveTip
          ? visible * t
          : t < .64
          ? (visible - tipLength) * t / .64
          : visible - tipLength + tipLength * (t - .64) / .36;
      final tangent = metric.getTangentForOffset(distance)!;
      final across = Offset(tangent.vector.dy, -tangent.vector.dx) * mirror;
      final flutter =
          math.sin(math.pi * t) *
          math.sin(math.pi * reach) *
          math.sin(t * math.pi * 2 - reach * 3) *
          width *
          curl *
          .55;
      final center = tangent.position + normal * flutter;
      final original = slot.size;
      for (final (vertex, side) in [(row.left, -1.0), (row.right, 1.0)]) {
        final restX =
            (vertex.dx - backdrop._tentacleRoot) *
            original.width *
            scale *
            mirror;
        final restY = vertex.dy * original.height * scale;
        final rest =
            origin +
            Offset(
              restX * cosine - restY * sine,
              restX * sine + restY * cosine,
            );
        final acrossDistance = (vertex - row.center).distance * ribbonWidth;
        final extended = center + across * (side * acrossDistance);
        positions.add(Offset.lerp(rest, extended, opens)!);
        source.add(
          Offset(
            vertex.dx.clamp(0.0, 1.0) * artwork.image.width,
            vertex.dy.clamp(0.0, 1.0) * artwork.image.height,
          ),
        );
      }
    }
    artwork.paint(
      canvas,
      positions,
      source,
      shadow: backdrop == OceanBackdrop.sunnyCove
          ? (offset: normal * (width * .17), color: const Color(0x66365950))
          : null,
    );
  }

  void _paintFallback(Canvas canvas, Path path) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(
          backdrop._bubbleEdge,
          const Color(0xff175653),
          .60,
        )!,
    );
  }
}

class _TextureSection {
  const _TextureSection(this.center, this.left, this.right);

  final Offset center;
  final Offset left;
  final Offset right;

  static const _segments = 28;
  static final _sandy = _spiral();
  static final _glass = _acrossRows(const [
    .61,
    .61,
    .60,
    .58,
    .54,
    .49,
    .49,
    .51,
    .49,
    .49,
  ]);
  static final _coral = _acrossRows(const [
    .68,
    .72,
    .71,
    .56,
    .37,
    .32,
    .41,
    .65,
    .82,
    .80,
  ]);

  static List<_TextureSection> forBackdrop(OceanBackdrop backdrop) =>
      switch (backdrop) {
        OceanBackdrop.sunnyCove => _sandy,
        OceanBackdrop.seaGlass => _glass,
        OceanBackdrop.coralGarden => _coral,
      };

  static List<_TextureSection> _acrossRows(List<double> centers) {
    return List.generate(_segments + 1, (index) {
      final t = index / _segments;
      final sample = t * (centers.length - 1);
      final base = sample.floor();
      final next = math.min(base + 1, centers.length - 1);
      final center =
          centers[base] + (centers[next] - centers[base]) * (sample - base);
      return _TextureSection(Offset(center, t), Offset(0, t), Offset(1, t));
    });
  }

  static List<_TextureSection> _spiral() {
    // The spine and radii follow the coiled ribbon in the sandy texture.
    const controls = [
      (64.0, 0.0, 15.0),
      (65.0, 14.0, 15.0),
      (67.5, 31.0, 17.0),
      (70.0, 49.0, 19.0),
      (69.0, 66.0, 19.0),
      (63.5, 84.0, 18.0),
      (55.0, 98.0, 17.0),
      (43.0, 109.0, 15.5),
      (30.5, 113.0, 13.0),
      (20.0, 110.0, 12.0),
      (13.0, 103.0, 11.0),
      (11.0, 93.0, 10.0),
      (15.0, 83.0, 10.5),
      (23.0, 75.0, 10.5),
      (33.0, 73.0, 10.5),
      (42.0, 77.0, 10.0),
      (46.0, 84.5, 8.7),
      (43.0, 91.7, 7.3),
      (36.5, 92.4, 5.4),
      (33.4, 89.6, 1.2),
    ];
    final spine = Path()..moveTo(controls.first.$1, controls.first.$2);
    for (var i = 0; i < controls.length - 1; i++) {
      Offset point(int index) {
        final (x, y, _) = controls[index.clamp(0, controls.length - 1)];
        return Offset(x, y);
      }

      final from = point(i);
      final to = point(i + 1);
      final inHandle = from + (to - point(i - 1)) / 6;
      final outHandle = to - (point(i + 2) - from) / 6;
      spine.cubicTo(
        inHandle.dx,
        inHandle.dy,
        outHandle.dx,
        outHandle.dy,
        to.dx,
        to.dy,
      );
    }
    final metric = spine.computeMetrics().first;
    Offset normalized(Offset point) => Offset(point.dx / 91, point.dy / 128);
    return List.generate(_segments + 1, (index) {
      final t = index / _segments;
      final sample = t * (controls.length - 1);
      final base = sample.floor();
      final next = math.min(base + 1, controls.length - 1);
      final radius =
          controls[base].$3 +
          (controls[next].$3 - controls[base].$3) * (sample - base);
      final tangent = metric.getTangentForOffset(metric.length * t)!;
      final offset = Offset(tangent.vector.dy, -tangent.vector.dx) * radius;
      return _TextureSection(
        normalized(tangent.position),
        normalized(tangent.position - offset),
        normalized(tangent.position + offset),
      );
    });
  }
}
