import 'package:flutter/widgets.dart';

enum GameSymbol {
  play,
  levels,
  rules,
  home,
  restart,
  pause,
  undo,
  back,
  close('assets/icons/close.png'),
  portrait('assets/icons/portrait.png');

  const GameSymbol([this._utilityAsset]);

  final String? _utilityAsset;

  String get asset => _utilityAsset ?? 'assets/icons/carved-glass/$name.webp';
}

class GameIcon extends StatelessWidget {
  const GameIcon(this.symbol, {super.key, this.size = 24});

  final GameSymbol symbol;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    symbol.asset,
    width: size,
    height: size,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}
