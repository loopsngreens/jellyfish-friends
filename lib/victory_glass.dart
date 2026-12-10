part of 'victory_panel.dart';

class _VictoryWindow extends StatelessWidget {
  const _VictoryWindow({
    required this.glass,
    required this.ink,
    required this.pearlY,
    required this.shellBottom,
    required this.reflection,
  });

  final DecorationImage glass;
  final Color ink;
  final double pearlY;
  final double shellBottom;
  final double reflection;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        left: 18,
        top: 36,
        right: 18,
        bottom: 9,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(36),
            boxShadow: [
              BoxShadow(
                color: ink.withValues(alpha: .29),
                blurRadius: 22,
                offset: const Offset(0, 9),
              ),
            ],
          ),
        ),
      ),
      Positioned.fill(
        child: DecoratedBox(decoration: BoxDecoration(image: glass)),
      ),
      Positioned.fill(
        child: CustomPaint(
          painter: _WindowReflection(
            pearlY: pearlY,
            shellBottom: shellBottom,
            reflection: reflection,
          ),
        ),
      ),
    ],
  );
}

class _WindowReflection extends CustomPainter {
  const _WindowReflection({
    required this.pearlY,
    required this.shellBottom,
    required this.reflection,
  });

  final double pearlY;
  final double shellBottom;
  final double reflection;

  @override
  void paint(Canvas canvas, Size size) {
    if (reflection <= 0) return;
    final center = Offset(size.width * .5, (pearlY + shellBottom) / 2);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(size.width * .71, center.dy * 1.7);
    const pool = Rect.fromLTWH(-.5, -.5, 1, 1);
    canvas.drawOval(
      pool,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xffffe9ad).withValues(alpha: .60 * reflection),
            const Color(0xffffedbf).withValues(alpha: .32 * reflection),
            const Color(0x00fff1cb),
          ],
          stops: const [0, .46, 1],
        ).createShader(pool),
    );
    canvas.restore();

    final w = size.width;
    final y = shellBottom;
    final arc = Path()
      ..moveTo(w * .207, y - 17)
      ..cubicTo(w * .253, y + 12, w * .407, y + 8, w * .475, y + 8)
      ..cubicTo(w * .655, y + 9, w * .737, y + 5, w * .791, y - 14);
    final gradient = LinearGradient(
      colors: [
        const Color(0x00fff6d7),
        const Color(0xfffff8df).withValues(alpha: .77 * reflection),
        const Color(0x00fff6d7),
      ],
    ).createShader(arc.getBounds());
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
      ..shader = gradient;
    canvas.drawPath(arc, stroke);
    canvas.drawPath(
      arc,
      stroke
        ..maskFilter = null
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _WindowReflection oldDelegate) =>
      pearlY != oldDelegate.pearlY ||
      shellBottom != oldDelegate.shellBottom ||
      reflection != oldDelegate.reflection;
}

class _ButtonReflection extends CustomPainter {
  const _ButtonReflection(this.reflection);

  final double reflection;

  @override
  void paint(Canvas canvas, Size size) {
    if (reflection <= 0) return;
    final w = size.width;
    final h = size.height;
    final face = RRect.fromRectAndRadius(
      Rect.fromLTRB(5, 7, w - 5, h - 8),
      const Radius.circular(16),
    );
    canvas.save();
    canvas.clipRRect(face, doAntiAlias: true);
    canvas.translate(w * .5, h * .265);
    canvas.scale(w * .87, h * .74);
    const halo = Rect.fromLTWH(-.5, -.5, 1, 1);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xfffff2cc).withValues(alpha: .75 * reflection),
            const Color(0xfffff1c7).withValues(alpha: .24 * reflection),
            const Color(0x00fff1c7),
          ],
          stops: const [0, .52, 1],
        ).createShader(halo),
    );
    canvas.restore();

    final shimmer = Path()
      ..moveTo(w * .19, h * .254)
      ..cubicTo(w * .34, h * .149, w * .65, h * .153, w * .82, h * .244);
    canvas.drawPath(
      shimmer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            const Color(0x00fff9e1),
            const Color(0xfffff9e1).withValues(alpha: .91 * reflection),
            const Color(0x00fff9e1),
          ],
        ).createShader(shimmer.getBounds()),
    );
  }

  @override
  bool shouldRepaint(covariant _ButtonReflection oldDelegate) =>
      reflection != oldDelegate.reflection;
}
