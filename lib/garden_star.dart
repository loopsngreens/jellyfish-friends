import 'package:flutter/widgets.dart';

import 'puzzle.dart';

class GardenStar extends StatelessWidget {
  const GardenStar({super.key, required this.goal, required this.friends})
    : assert(goal >= 1 && goal <= 4 && friends >= 0 && friends <= goal);
  final int goal;
  final int friends;

  static const _crown = <List<(double, double)>>[
    [],
    [(50, 16)],
    [(38, 20), (62, 20)],
    [(25, 26), (50, 13), (75, 26)],
    [(14, 30), (37, 16), (63, 16), (86, 30)],
  ];

  @override
  Widget build(BuildContext context) {
    final size = goal == 4 ? 24.0 : 27.0;
    return FittedBox(
      child: SizedBox.square(
        dimension: 100,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Image.asset(Feature.star.gardenAsset),
            for (final (i, (x, y)) in _crown[goal].indexed)
              Positioned(
                left: x - size / 2,
                top: y - size / 2,
                width: size,
                height: size,
                child: Image.asset(
                  i < friends
                      ? 'assets/depths/rose-open.webp'
                      : 'assets/depths/rose-bud.webp',
                  gaplessPlayback: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
