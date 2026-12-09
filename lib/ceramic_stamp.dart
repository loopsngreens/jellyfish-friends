import 'package:flutter/widgets.dart';

class CeramicStamp extends StatelessWidget {
  const CeramicStamp(this.text, {super.key, required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -.105,
      child: Text(
        text,
        textAlign: TextAlign.center,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: const Color(0xff30473f),
          fontFamily: 'Bree Serif',
          fontSize: size,
          height: 1,
          shadows: const [
            Shadow(color: Color(0xbff4fff2), offset: Offset(.7, 1)),
          ],
        ),
      ),
    );
  }
}
