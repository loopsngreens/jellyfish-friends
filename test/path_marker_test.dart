import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/depths.dart';
import 'package:jellyfish_friends/path_marker.dart';

class _FailingBundle extends CachingAssetBundle {
  final first = Completer<ByteData>();
  int requests = 0;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object>{})!;
    }
    if (++requests == 1) return first.future;
    throw FlutterError('Image unavailable: $key');
  }
}

void main() {
  test('Every path feature in the catalog has a fallback', () {
    expect({
      for (final puzzle in depthLevels)
        for (final cell in puzzle.paths.keys) puzzle.features[cell]!,
    }, pathFeatures);
  });

  for (final feature in pathFeatures) {
    testWidgets(
      '${feature.name} stays visible while loading and after both failures',
      (tester) async {
        final bundle = _FailingBundle();
        await tester.pumpWidget(
          DefaultAssetBundle(
            bundle: bundle,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: SizedBox.square(
                  dimension: 46,
                  child: PathMarker(feature),
                ),
              ),
            ),
          ),
        );
        final symbol = find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              w.painter is PathSymbol &&
              (w.painter as PathSymbol).feature == feature,
        );
        await tester.pump();
        expect(bundle.requests, 1);
        expect(tester.getSize(symbol), const Size.square(46));
        bundle.first.completeError(FlutterError('Offline'));
        await tester.pump();
        await tester.pump();
        expect(symbol, findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 3));
        expect(bundle.requests, 2);
        expect(symbol, findsOneWidget);
        expect(find.bySemanticsLabel(feature.title), findsOneWidget);
      },
    );
  }
}
