import 'package:material_ui/material_ui.dart';

import 'levels.dart';

class VictoryShell extends StatelessWidget {
  const VictoryShell({
    super.key,
    required this.pack,
    required this.side,
    required this.blend,
  });

  final LevelPack pack;
  final double side;
  final double blend;

  static double pearlHeight(LevelPack pack) =>
      pack == LevelPack.coralGarden ? .685 : .71;

  @override
  Widget build(BuildContext context) {
    final closed = _shell(LevelProgress.closed);
    final open = Stack(
      fit: StackFit.expand,
      children: [
        _shell(LevelProgress.open),
        CustomPaint(
          painter: _GlowingPearl(center: Offset(.5, pearlHeight(pack))),
        ),
      ],
    );
    return SizedBox.square(
      dimension: side,
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (blend < 1) Opacity(opacity: 1 - blend, child: closed),
            if (blend > 0) Opacity(opacity: blend, child: open),
          ],
        ),
      ),
    );
  }

  Widget _shell(LevelProgress progress) => Image.asset(
    pack.shellAsset(progress),
    fit: BoxFit.contain,
    alignment: Alignment.bottomCenter,
    excludeFromSemantics: true,
  );
}

class _GlowingPearl extends CustomPainter {
  const _GlowingPearl({required this.center});

  final Offset center;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(center.dx * size.width, center.dy * size.height);
    final pearl = size.width * .108;
    final halo = Rect.fromCircle(center: origin, radius: pearl * 2.65);
    final sphere = Rect.fromCircle(center: origin, radius: pearl);
    canvas.drawCircle(
      origin,
      halo.width * .5,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xfffff7db), Color(0xa6ffebbd), Color(0x00ffebbd)],
          stops: [0, .33, 1],
        ).createShader(halo),
    );
    canvas.drawCircle(
      origin,
      pearl,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.37, -.43),
          radius: .85,
          colors: [Colors.white, Color(0xfffff4d9), Color(0xffd0a787)],
          stops: [0, .48, 1],
        ).createShader(sphere),
    );
    canvas.drawCircle(
      origin,
      pearl,
      Paint()
        ..color = const Color(0xbafff8e0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _GlowingPearl oldDelegate) =>
      center != oldDelegate.center;
}
