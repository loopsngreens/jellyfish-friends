import 'package:jellyfish_friends/ocean_board.dart';

import 'history.dart';

typedef StudyTheme = ({
  String title,
  String background,
  OceanBackdrop backdrop,
});

const bays = {
  'sandy-cove': ('Песчаная бухта', 'sunnyCove', [2, 3, 1, 4, 5]),
  'sea-glass': ('Стеклянное мелководье', 'seaGlass', [5, 3, 2, 1, 4]),
  'coral-garden': ('Коралловый сад', 'coralGarden', [1, 2, 4, 3, 5]),
  'silk-fjord': ('Шёлковый фьорд', 'silkFjord', [1, 2, 3, 4, 5]),
  'amber-forest': ('Янтарный лес', 'amberForest', [1, 2, 3, 4, 5]),
};

StudyTheme themeFor(HistoryCatalog source, int index) {
  final info = source.metadata(source.keys[index]);
  final String bay = info['bay'] ?? 'sandy-cove';
  final int position = info['position'] ?? 1;
  final (title, style, order) = bays[bay]!;
  final light = order[(position - 1) % order.length];
  return (
    title: info['bay'] == null ? '' : title,
    background: 'assets/design/pack-backgrounds/$bay-0$light.webp',
    backdrop: OceanBackdrop.values.byName(style),
  );
}
