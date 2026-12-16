import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'puzzle.dart';

const pathFeatures = {
  Feature.coral,
  Feature.algae,
  Feature.bubble,
  Feature.pearl,
  Feature.whirlpool,
};

class PathMarker extends StatefulWidget {
  const PathMarker(this.feature, {super.key});
  final Feature feature;

  @override
  State<PathMarker> createState() => _PathMarkerState();
}

class _PathMarkerState extends State<PathMarker> {
  Timer? _retry;
  bool _retried = false;

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(PathMarker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feature != widget.feature) {
      _retry?.cancel();
      _retry = null;
      _retried = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final feature = widget.feature;
    final fallback = CustomPaint(
      painter: PathSymbol(feature),
      size: Size.infinite,
    );
    return Semantics(
      label: feature.title,
      image: true,
      child: Image.asset(
        feature.asset,
        key: ValueKey((feature, _retried)),
        excludeFromSemantics: true,
        frameBuilder: (_, child, frame, _) => frame == null ? fallback : child,
        errorBuilder: (_, _, _) {
          if (!_retried) {
            _retry ??= Timer(const Duration(seconds: 1), () async {
              final config = createLocalImageConfiguration(context);
              await AssetImage(feature.asset).evict(configuration: config);
              if (mounted && widget.feature == feature) {
                setState(() => _retried = true);
              }
            });
          }
          return fallback;
        },
      ),
    );
  }
}

// No fonts, images or network requests are needed to draw these symbols.
class PathSymbol extends CustomPainter {
  const PathSymbol(this.feature);
  final Feature feature;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 100);
    const light = Color(0xfffff8dc);
    const dark = Color(0xff123b51);
    void stroke(Path path, double width, Color color) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width
          ..color = color,
      );
    }

    void disc(double radius, Color color, [Offset center = Offset.zero]) =>
        canvas.drawCircle(center, radius, Paint()..color = color);
    switch (feature) {
      case Feature.coral:
        final branches = Path()
          ..moveTo(0, 36)
          ..lineTo(0, -32)
          ..moveTo(0, 18)
          ..quadraticBezierTo(-32, 14, -32, -9)
          ..moveTo(-19, 11)
          ..lineTo(-19, -20)
          ..moveTo(0, 4)
          ..quadraticBezierTo(26, 4, 26, -26)
          ..moveTo(18, -4)
          ..lineTo(36, -4)
          ..moveTo(0, -12)
          ..lineTo(12, -33);
        stroke(branches, 19, dark);
        stroke(branches, 15, light);
        stroke(branches, 10, const Color(0xffff5338));
        stroke(
          Path()
            ..moveTo(-14, 36)
            ..lineTo(14, 36),
          10,
          const Color(0xffffbc54),
        );
      case Feature.algae:
        final leaves = Path()
          ..moveTo(0, 34)
          ..cubicTo(24, 6, -22, -8, 6, -36)
          ..moveTo(-6, 32)
          ..cubicTo(-12, 8, -35, 18, -31, -16)
          ..moveTo(7, 32)
          ..cubicTo(11, 9, 39, 12, 32, -20);
        stroke(leaves, 21, dark);
        stroke(leaves, 17, const Color(0xffddff83));
        stroke(leaves, 10, const Color(0xff5ca929));
        stroke(
          Path()
            ..moveTo(-12, 36)
            ..lineTo(12, 36),
          10,
          const Color(0xff75e2c5),
        );
      case Feature.bubble:
        final ring = Path()
          ..addOval(Rect.fromCircle(center: Offset.zero, radius: 34));
        stroke(ring, 15, dark);
        stroke(ring, 11, const Color(0xffb0f6ff));
        stroke(ring, 5, const Color(0xffd2a4ff));
        stroke(
          Path()..addArc(const Rect.fromLTWH(-33, -33, 66, 66), 3.6, .7),
          8,
          light,
        );
        disc(4, light, const Offset(27, 18));
      case Feature.pearl:
        disc(39, dark);
        disc(36, const Color(0xfff5b43b));
        canvas.drawCircle(
          const Offset(0, -4),
          31,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-.35, -.4),
              radius: .75,
              colors: [Color(0xffffffff), Color(0xffffe6d5), Color(0xffbf93ba)],
            ).createShader(const Rect.fromLTWH(-31, -35, 62, 62)),
        );
        disc(6, light, const Offset(-12, -16));
        stroke(
          Path()
            ..moveTo(-32, 14)
            ..quadraticBezierTo(0, 36, 32, 14),
          6,
          const Color(0xffffd365),
        );
      case Feature.whirlpool:
        disc(42, light);
        disc(39, const Color(0xff048fc5));
        disc(17, const Color(0xff163d91));
        for (var i = 0; i < 3; i++) {
          stroke(
            Path()
              ..moveTo(-36, 0)
              ..cubicTo(-24, -27, 12, -26, 9, -3),
            8,
            const Color(0xffb4ffff),
          );
          canvas.rotate(math.pi * 2 / 3);
        }
      default:
        throw ArgumentError.value(feature);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PathSymbol oldDelegate) => feature != oldDelegate.feature;
}
