import 'dart:ui' show Size;

import 'package:flutter/widgets.dart' show AssetImage, Image;
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/main.dart';
import 'package:jellyfish_friends/ocean_board.dart';

Finder jelly(int number) => find.bySemanticsLabel(RegExp('^Медуза $number\\.'));

String faceAsset(WidgetTester tester, int number) {
  final images = tester.widgetList<Image>(
    find.descendant(of: jelly(number), matching: find.byType(Image)),
  );
  return (images.last.image as AssetImage).assetName.split('/').last;
}

void main() {
  testWidgets('размер учитывает свободное место на плотном поле', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const JellyfishFriends());
    final spaciousSize = tester.getSize(jelly(1)).width;

    await tester.ensureVisible(find.text('Лунный риф'));
    await tester.tap(find.text('Лунный риф'));
    await tester.pumpAndSettle();
    final size = tester.getSize(jelly(4)).width;
    final distance =
        (tester.getCenter(jelly(2)) - tester.getCenter(jelly(5))).distance;
    expect(size, lessThan(spaciousSize));
    expect(size * 1.14, lessThan(distance));
  });

  testWidgets('три фона распределяются по полям и сохраняются при возврате', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const JellyfishFriends());

    OceanBackdrop currentBackdrop() =>
        tester.widget<OceanBoard>(find.byType(OceanBoard)).backdrop;
    final first = currentBackdrop();

    await tester.tap(find.text('Сад пузырьков'));
    await tester.pumpAndSettle();
    final second = currentBackdrop();
    await tester.tap(find.text('Лунный риф'));
    await tester.pumpAndSettle();
    final third = currentBackdrop();
    expect({first, second, third}, equals(OceanBackdrop.values.toSet()));

    await tester.tap(find.text('Тихая бухта'));
    await tester.pumpAndSettle();
    expect(currentBackdrop(), first);
  });

  testWidgets('выбор, отмена выбора, двойная связь и удаление на телефоне', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const JellyfishFriends());

    await tester.tap(jelly(7));
    await tester.pumpAndSettle();
    expect(find.text('Теперь нажми на соседнюю медузу.'), findsOneWidget);
    await tester.tap(jelly(7));
    await tester.pumpAndSettle();
    expect(
      find.text('Нажми на медузу, чтобы вытянуть щупальце.'),
      findsOneWidget,
    );

    for (var connection = 0; connection < 2; connection++) {
      await tester.tap(jelly(7));
      await tester.pumpAndSettle();
      await tester.tap(jelly(8));
      await tester.pumpAndSettle();
    }
    expect(
      find.bySemanticsLabel('Медуза 7. Число 3. Свободных щупалец 1'),
      findsOneWidget,
    );
    final bridge = find.bySemanticsLabel(
      'Связь между медузами 7 и 8. Убрать одно соединение',
    );
    await tester.tap(bridge);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Медуза 7. Число 3. Свободных щупалец 2'),
      findsOneWidget,
    );
    await tester.tap(find.text('Сначала'));
    await tester.pumpAndSettle();
    expect(bridge, findsNothing);
    await tester.tap(find.text('Отменить'));
    await tester.pumpAndSettle();
    expect(bridge, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('лица следуют за состоянием поля и сохраняют выбранный вариант', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const JellyfishFriends());
    final variants = [
      for (var number = 1; number <= 9; number++)
        faceAsset(tester, number).split('_').first,
    ];
    expect(faceAsset(tester, 1), endsWith('_sad.png'));

    Future<void> connect(int first, int second) async {
      await tester.tap(jelly(first));
      await tester.pump();
      await tester.tap(jelly(second));
      await tester.pumpAndSettle();
    }

    await connect(1, 2);
    expect(faceAsset(tester, 1), endsWith('_joyful.png'));
    expect(faceAsset(tester, 2), endsWith('_calm.png'));
    for (final (first, second) in const [
      (2, 3),
      (2, 3),
      (4, 7),
      (5, 8),
      (5, 8),
      (6, 9),
      (6, 9),
      (7, 8),
      (7, 8),
      (8, 9),
    ]) {
      await connect(first, second);
    }
    expect(
      find.text('Получилось несколько компаний. Соедини всех в одну.'),
      findsOneWidget,
    );
    for (var number = 1; number <= 9; number++) {
      final asset = faceAsset(tester, number);
      expect(asset, startsWith('${variants[number - 1]}_'));
      expect(asset, endsWith('_confused.png'));
    }
    await tester.tap(find.text('Отменить'));
    await tester.pumpAndSettle();
    expect(faceAsset(tester, 1), endsWith('_joyful.png'));
    expect(faceAsset(tester, 8), endsWith('_calm.png'));
  });
}
