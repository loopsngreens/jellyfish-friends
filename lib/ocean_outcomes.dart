part of 'ocean_board.dart';

class _OutcomeGeometry {
  _OutcomeGeometry(Game game, _Grid grid, OceanBackdrop backdrop)
    : unit = grid.jellySize,
      width = grid.bridgeWidth,
      centers = [
        for (final fish in game.puzzle.jellyfish)
          grid.at(fish.column, fish.row),
      ] {
    for (final pair in game.bridges.entries) {
      for (final (index, strand) in game.strandsFor(pair.key).indexed) {
        final first = centers[strand.first];
        final second = centers[strand.second];
        final drawing = _LinkDrawing.forLink(
          backdrop,
          grid,
          first,
          second,
          _bridgeLane(index, pair.value).toDouble(),
          1,
        );
        if (drawing == null) continue;
        links.add((
          strand: strand,
          joint: drawing.joint,
          first: drawing.connectedArm(first, leading: true),
          second: drawing.connectedArm(second, leading: false),
        ));
      }
    }
  }

  final double unit;
  final double width;
  final List<Offset> centers;
  final links =
      <({BridgeStrand strand, Offset joint, Path first, Path second})>[];

  List<_CompanyShape> companyShapes(List<List<int>> companies) {
    return [
      for (final (index, members) in companies.indexed)
        _companyShape(index, members),
    ];
  }

  _CompanyShape _companyShape(int index, List<int> members) {
    final bodies = Path();
    final arms = Path();
    for (final member in members) {
      bodies.addOval(
        Rect.fromCenter(
          center: centers[member] - Offset(0, unit * .045),
          width: unit * 1.04,
          height: unit * .87,
        ),
      );
    }
    final included = members.toSet();
    for (final link in links) {
      if (!included.contains(link.strand.first)) continue;
      arms.addPath(link.first, Offset.zero);
      arms.addPath(link.second, Offset.zero);
    }
    return _CompanyShape(
      bodies,
      arms,
      width,
      _companyColors[index % _companyColors.length],
    );
  }

  _VictoryWave victoryWave(BridgeStrand source) {
    final tracks = [
      for (final link in links)
        (
          strand: link.strand,
          joint: link.joint,
          first: _atJoint(link.first, link.joint),
          second: _atJoint(link.second, link.joint),
        ),
    ];
    final origin = tracks
        .where((track) => identical(track.strand, source))
        .firstOrNull;
    if (origin == null) return _VictoryWave(Offset.zero, const [], width, unit);

    final arrival = List.filled(centers.length, double.infinity);
    arrival[source.first] = origin.first.length;
    arrival[source.second] = origin.second.length;
    // Multiple routes can reach a jellyfish. Use the shortest routed distance.
    for (var pass = 1; pass < centers.length; pass++) {
      var changed = false;
      for (final track in tracks) {
        final first = track.strand.first;
        final second = track.strand.second;
        final length = track.first.length + track.second.length;
        if (arrival[first] + length < arrival[second]) {
          arrival[second] = arrival[first] + length;
          changed = true;
        }
        if (arrival[second] + length < arrival[first]) {
          arrival[first] = arrival[second] + length;
          changed = true;
        }
      }
      if (!changed) break;
    }
    final arms = <_WaveArm>[];
    for (final track in tracks) {
      final first = arrival[track.strand.first];
      final second = arrival[track.strand.second];
      final joint = identical(track.strand, source)
          ? 0.0
          : math.min(first + track.first.length, second + track.second.length);
      arms.add(_WaveArm(track.first, first, joint));
      arms.add(_WaveArm(track.second, second, joint));
    }
    return _VictoryWave(origin.joint, arms, width, unit);
  }

  ui.PathMetric _atJoint(Path path, Offset joint) {
    final route = path.computeMetrics().first;
    var closest = route.length;
    var smallest = double.infinity;
    for (var sample = 0; sample <= 16; sample++) {
      final offset =
          route.length - math.min(route.length, width * 4) * sample / 16;
      final point = route.getTangentForOffset(offset)!.position;
      final distance = (point - joint).distanceSquared;
      if (distance >= smallest) continue;
      smallest = distance;
      closest = offset;
    }
    return closest > 0 && closest < route.length
        ? route.extractPath(0, closest).computeMetrics().first
        : route;
  }
}

const _companyColors = [
  Color(0xff1e649a),
  Color(0xff9c4827),
  Color(0xff694295),
  Color(0xff176a51),
  Color(0xffa13f69),
  Color(0xff456321),
  Color(0xff375197),
  Color(0xff94446f),
];

class _CompanyShape {
  const _CompanyShape(this.bodies, this.arms, this.width, this.color);

  final Path bodies;
  final Path arms;
  final double width;
  final Color color;
}

class _CompanyEffect extends StatelessWidget {
  const _CompanyEffect({
    super.key,
    required this.shapes,
    required this.animate,
  });

  static const interval = 350;
  static const pulse = 540;
  final List<_CompanyShape> shapes;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final end = interval * (shapes.length - 1) + pulse;
    return IgnorePointer(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            begin: animate ? 0 : end.toDouble(),
            end: end.toDouble(),
          ),
          duration: animate ? Duration(milliseconds: end) : Duration.zero,
          builder: (context, elapsed, child) => CustomPaint(
            painter: _CompanyPainter(
              shapes,
              animate ? elapsed : end.toDouble(),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompanyPainter extends CustomPainter {
  const _CompanyPainter(this.shapes, this.elapsed);

  final List<_CompanyShape> shapes;
  final double elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (index, shape) in shapes.indexed) {
      final time = elapsed - index * _CompanyEffect.interval;
      if (time < 0) break;
      final pulse = math.sin(
        math.pi * (time / _CompanyEffect.pulse).clamp(0.0, 1.0),
      );
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      final outer = shape.width * (2.45 + pulse * .72);
      final rim = 1.35 + 1.15 * pulse;
      final bounds = shape.bodies
          .getBounds()
          .expandToInclude(shape.arms.getBounds())
          .inflate(outer);
      final shade = shape.color.withValues(alpha: .09 + .17 * pulse);
      canvas.drawPath(shape.bodies, Paint()..color = shade);
      canvas.drawPath(
        shape.arms,
        line
          ..strokeWidth = outer
          ..color = shade,
      );
      canvas.saveLayer(bounds, Paint());
      final color = shape.color.withValues(alpha: .78 + .18 * pulse);
      canvas.drawPath(shape.bodies, Paint()..color = color);
      canvas.drawPath(
        shape.bodies,
        line
          ..strokeWidth = rim * 2
          ..color = color,
      );
      canvas.drawPath(
        shape.arms,
        line
          ..strokeWidth = outer
          ..color = color,
      );
      // Subtract the union of the interiors so contours join at branches.
      canvas.drawPath(shape.bodies, Paint()..blendMode = BlendMode.dstOut);
      canvas.drawPath(
        shape.arms,
        line
          ..color = const Color(0xff000000)
          ..blendMode = BlendMode.dstOut
          ..strokeWidth = math.max(0.5, outer - rim * 2),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CompanyPainter oldDelegate) =>
      shapes != oldDelegate.shapes || elapsed != oldDelegate.elapsed;
}

class _WaveArm {
  _WaveArm(this.path, this.from, this.to);

  final ui.PathMetric path;
  final double from;
  final double to;
  double get split => ((to + path.length - from) / 2).clamp(0.0, path.length);
  double get farthest => math.min(from + split, to + path.length - split);
}

class _VictoryWave {
  _VictoryWave(this.origin, this.arms, this.width, double unit)
    : tail = unit * .68,
      reach = arms.fold<double>(
        0,
        (longest, arm) => math.max(longest, arm.farthest),
      );

  final Offset origin;
  final List<_WaveArm> arms;
  final double width;
  final double tail;
  final double reach;
}

class _VictoryEffect extends StatelessWidget {
  const _VictoryEffect({super.key, required this.wave, required this.onEnd});

  final _VictoryWave wave;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1500),
        onEnd: onEnd,
        builder: (context, fraction, child) => fraction == 1
            ? const SizedBox.expand()
            : CustomPaint(painter: _VictoryPainter(wave, fraction)),
      ),
    ),
  );
}

class _VictoryPainter extends CustomPainter {
  const _VictoryPainter(this.wave, this.fraction);

  final _VictoryWave wave;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    if (fraction >= 1 || wave.arms.isEmpty) return;
    final head = fraction * (wave.reach + wave.tail);
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final arm in wave.arms) {
      final split = arm.split;
      _front(canvas, arm.path, gold, 0, split, head - arm.from, forward: true);
      _front(
        canvas,
        arm.path,
        gold,
        split,
        arm.path.length,
        head - arm.to,
        forward: false,
      );
    }
    if (fraction < .2) {
      final radius = wave.width * (3 + 8 * fraction);
      final glow = Rect.fromCircle(center: wave.origin, radius: radius);
      canvas.drawCircle(
        wave.origin,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.lerp(
                const Color(0xfffff5c3),
                const Color(0x00fff5c3),
                fraction / .2,
              )!,
              const Color(0x00fff5c3),
            ],
          ).createShader(glow),
      );
    }
  }

  void _front(
    Canvas canvas,
    ui.PathMetric path,
    Paint paint,
    double low,
    double high,
    double position, {
    required bool forward,
  }) {
    if (high <= low) return;
    final length = path.length;
    final start = forward ? position - wave.tail : length - position;
    final end = forward ? position : length - position + wave.tail;
    final clippedStart = math.max(low, start);
    final clippedEnd = math.min(high, end);
    if (clippedEnd <= clippedStart) return;
    final trail = path.extractPath(clippedStart, clippedEnd);
    final tip = forward ? clippedEnd : clippedStart;
    final age = (forward ? end - tip : tip - start) / wave.tail;
    final strength = (1 - age).clamp(0.0, 1.0);
    canvas.drawPath(
      trail,
      paint
        ..strokeWidth = wave.width * 1.75
        ..color = const Color(0xffffd67c).withValues(alpha: strength * .45),
    );
    canvas.drawPath(
      trail,
      paint
        ..strokeWidth = wave.width * .62
        ..color = const Color(0xfffffce4).withValues(alpha: strength * .98),
    );
  }

  @override
  bool shouldRepaint(covariant _VictoryPainter oldDelegate) =>
      wave != oldDelegate.wave || fraction != oldDelegate.fraction;
}
