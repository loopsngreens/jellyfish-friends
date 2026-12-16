// Run in the isolated project prepared by stage_series.cjs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../series.dart';
import '../study/series_history.dart';
import '../study/themes.dart';

void main() {
  test('Пять тем, все номера, ID и ресурсы веб-сборки', () {
    const names = [
      'sandy-cove',
      'sea-glass',
      'coral-garden',
      'silk-fjord',
      'amber-forest',
    ];
    final seen = <String>{};
    final backgrounds = <String, int>{};
    final catalog = seriesHistoryCatalog;
    expect(catalog.keys.length, 250);
    expect(series.length, 250);
    for (final (i, b) in series.indexed) {
      final bay = names[i ~/ 50];
      expect(b.number, i + 1);
      expect(b.position, i % 50 + 1);
      expect(b.bay, bay);
      expect(seen.add(b.id), isTrue);
      expect(
        catalog.keys[i] == b.id &&
            catalog.indices[b.id] == i &&
            catalog.grids[b.id] == b.grid,
        isTrue,
      );
      expect(catalog.metadata(b.id), {'bay': bay, 'position': i % 50 + 1});
      final theme = themeFor(catalog, i);
      expect(theme.title, bays[bay]!.$1);
      expect(
        theme.background,
        startsWith('assets/design/pack-backgrounds/$bay-0'),
      );
      backgrounds.update(theme.background, (v) => v + 1, ifAbsent: () => 1);
      final prefix = i < 50 ? 'sunny-cove' : bay;
      final face = ['puppet', 'glass', 'paper', 'silk', 'amber'][i ~/ 50];
      expect(theme.backdrop.file, '$prefix.webp');
      for (final asset in [
        theme.background,
        theme.backdrop.dome.assetName,
        theme.backdrop.tentacle.assetName,
        theme.backdrop.compactTentacle.assetName,
        for (final e in ['sad', 'calm', 'joyful', 'confused'])
          'assets/faces/$face-$e.webp',
      ]) {
        expect(File('build/web/assets/$asset').lengthSync(), greaterThan(0));
      }
    }
    expect(backgrounds.length, 25);
    expect(backgrounds.values, everyElement(10));
  });
}
