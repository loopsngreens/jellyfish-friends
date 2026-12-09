import 'package:flutter/widgets.dart';

class BrushIcon extends StatelessWidget {
  const BrushIcon(this.name, {super.key, this.size = 24, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icons/$name.png',
      width: size,
      height: size,
      color: color,
      excludeFromSemantics: true,
    );
  }
}
