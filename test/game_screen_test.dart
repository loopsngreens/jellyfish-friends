import 'dart:convert';
import 'dart:ui' show PointerDeviceKind, SemanticsAction, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show
        AnimatedBuilder,
        Animation,
        AssetImage,
        BoxDecoration,
        ClipPath,
        CustomPaint,
        DecoratedBox,
        Image,
        Row,
        SizedBox,
        Transform,
        ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/ceramic_stamp.dart';
import 'package:jellyfish_friends/glass_icon_button.dart';
import 'package:jellyfish_friends/game_mode.dart';
import 'package:jellyfish_friends/lagoon_button.dart';
import 'package:jellyfish_friends/levels.dart';
import 'package:jellyfish_friends/main.dart';
import 'package:jellyfish_friends/ocean_board.dart';
import 'package:jellyfish_friends/puzzle.dart';

Finder jelly(int number) => find.bySemanticsLabel(RegExp('^Медуза $number\\.'));

String expression(WidgetTester tester, int number) =>
    tester.getSemantics(jelly(number)).getSemanticsData().value;

Future<void> startApp(WidgetTester tester) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(const JellyfishFriends());
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, String label) async {
  final text = find.text(label);
  final button = text.evaluate().isNotEmpty
      ? text
      : find.bySemanticsLabel(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> tapControl(WidgetTester tester, String label) async {
  final button = find.bySemanticsLabel(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> goHome(WidgetTester tester) async {
  await tapControl(tester, 'Меню партии');
  await tapControl(tester, 'На главную');
}

Finder cove(LevelPack pack) => find.bySemanticsLabel(
  '${pack.title}. Уровни ${pack.firstLevel + 1}–${pack.endLevel}',
);

Finder levelChoice(int number) =>
    find.bySemanticsLabel(RegExp('^Уровень $number\\. '));

Finder glassControl(String label) => find.byWidgetPredicate(
  (widget) => widget is GlassIconButton && widget.label == label,
);

void expectFieldArtwork(String file) {
  final asset = AssetImage('assets/design/pack-backgrounds/$file.webp');
  expect(
    find.ancestor(
      of: find.byType(OceanBoard),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).image?.image == asset,
      ),
    ),
    findsOneWidget,
  );
}

void expectStartArtwork(String scene) {
  expect(find.bySemanticsLabel('Jellyfish Friends'), findsOneWidget);
  expect(
    find.image(const AssetImage('assets/branding/title-milk-pearl.webp')),
    findsOneWidget,
  );
  final artwork = AssetImage('assets/backgrounds/start-$scene.webp');
  expect(
    find.byWidgetPredicate(
      (widget) => widget is Image && widget.image == artwork,
    ),
    findsWidgets,
  );
}

bool levelPickerEnabled(WidgetTester tester) =>
    tester.widget<GlassIconButton>(glassControl('Уровни')).onPressed != null;

Future<void> tapChoice(WidgetTester tester, Finder choice) async {
  await tester.ensureVisible(choice);
  await tester.tap(choice);
  await tester.pumpAndSettle();
}

Future<void> chooseField(WidgetTester tester, String title) async {
  if (find.byType(OceanBoard).evaluate().isNotEmpty) await goHome(tester);
  await press(tester, 'Уровни');
  final number = int.parse(title.split(' ').last);
  await tapChoice(tester, cove(LevelPack.forLevel(number - 1)));
  await tapChoice(tester, levelChoice(number));
}

Future<void> skipTutorial(WidgetTester tester) async {
  await press(tester, 'Играть');
  await press(tester, 'Пропустить');
}

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('jellyfish_friends/progress'),
          (call) async => null,
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('jellyfish_friends/progress'),
          null,
        );
  });
  const desktop = TargetPlatformVariant({TargetPlatform.windows});

  testWidgets('эмблема и жемчужина под названием по центру главной', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(1536, 738),
      Size(1920, 923),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      for (final mode in GameMode.values) {
        final title = tester.getRect(find.text(mode.title));
        final dots = tester.getRect(
          find.descendant(
            of: find.byType(ModeSwitch),
            matching: find.byType(Row),
          ),
        );
        expect(dots.top, greaterThanOrEqualTo(title.bottom - .01));
        expect(dots.center.dx, closeTo(size.width / 2, .1));
        expect(title.center.dx, closeTo(dots.center.dx, .1));
        if (mode == GameMode.depths) {
          expect(
            tester.getRect(glassControl('Играть')).bottom,
            lessThanOrEqualTo(size.height),
          );
        }
        await tester.tap(find.text(mode.title));
        await tester.pumpAndSettle();
      }
    }
  }, variant: desktop);

  testWidgets('глубины доступны до обучения, обычные уровни остаются закрыты', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    await tester.drag(find.text('Знакомые воды'), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(find.text('Неизведанные глубины'), findsOneWidget);
    expect(
      tester.widget<GlassIconButton>(glassControl('Правила')).onPressed,
      isNotNull,
    );
    await press(tester, 'Играть');
    expect(find.text(Feature.coral.rule), findsOneWidget);
    await press(tester, 'Правила');
    expect(find.text('Коралл'), findsOneWidget);
    await press(tester, 'Понятно');
    await goHome(tester);
    await press(tester, 'Уровни');
    expect(find.text('Скоро'), findsNWidgets(2));
    expect(find.text('101–150'), findsOneWidget);
    expect(find.text('51–100'), findsOneWidget);
    expect(find.text('1–50'), findsOneWidget);
    await press(tester, 'Неизведанные глубины');
    expect(levelPickerEnabled(tester), isFalse);
    await skipTutorial(tester);
    expect(find.byType(OceanBoard), findsOneWidget);
  });

  testWidgets(
    'глубины восстанавливают ходы и позволяют открыть последнее поле',
    (tester) async {
      String? saved = jsonEncode({
        'version': 3,
        'depths1': {
          'visited': [50],
          'games': [
            ...List.filled(50, []),
            [
              ['connect', 3, 4],
            ],
          ],
        },
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('jellyfish_friends/progress'),
            (call) async {
              if (call.method == 'load') return saved;
              if (call.method == 'save') saved = call.arguments as String;
              return null;
            },
          );
      await startApp(tester);
      await skipTutorial(tester);
      await tapChoice(tester, jelly(1));
      await tapChoice(tester, jelly(2));
      await goHome(tester);
      await press(tester, 'Знакомые воды');
      await press(tester, 'Играть');
      final deep = jsonDecode(saved!)['depths1'];
      expect(deep['glassEdition'], 2);
      expect(deep['games'][50], isEmpty);
      expect(deep['visited'], isNot(contains(50)));
      expect(deep['previousGlass']['games'][0], [
        ['connect', 3, 4],
      ]);
      expect(deep['previousGlass']['visited'], [50]);
      await tapChoice(tester, jelly(1));
      await tapChoice(tester, jelly(2));
      await tapControl(tester, 'Меню партии');
      expect(find.bySemanticsLabel('Неизведанные глубины'), findsOneWidget);
      await tapControl(tester, 'На главную');
      await tester.pumpWidget(const SizedBox.shrink());
      await startApp(tester);
      Game current() => tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
      await press(tester, 'Продолжить');
      expect(current().bridgeCount, 1);
      expect(current().puzzle.features, isEmpty);
      await goHome(tester);
      await press(tester, 'Знакомые воды');
      await press(tester, 'Продолжить');
      expect(current().bridgeCount, 1);
      expect(current().puzzle.features.values, contains(Feature.coral));
      await chooseField(tester, 'Уровень 50');
      expect(current().puzzle.features, hasLength(4));
      await press(tester, 'Правила');
      expect(find.text('Водоворот'), findsOneWidget);
    },
    variant: desktop,
  );

  testWidgets('стеклянная бухта глубин доступна от 51 до 100', (tester) async {
    await startApp(tester);
    await press(tester, 'Знакомые воды');
    for (final number in [51, 100]) {
      await press(tester, 'Уровни');
      await tapChoice(
        tester,
        find.bySemanticsLabel('Стеклянное мелководье. Уровни 51–100'),
      );
      await tapChoice(tester, levelChoice(number));
      final game = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
      expect(game.puzzle.title, 'Уровень $number');
      if (number == 51) {
        expectFieldArtwork('sea-glass-05');
        await tapChoice(tester, find.bySemanticsLabel(RegExp('^Крабик ')));
        await tapChoice(
          tester,
          find.bySemanticsLabel(RegExp('^Морской конёк ')),
        );
        expect(game.bridgeCount, 1);
      }
      await press(tester, 'Правила');
      expect(find.text(Feature.crab.rule), findsOneWidget);
      await press(tester, 'Понятно');
      await goHome(tester);
    }
  }, variant: desktop);

  testWidgets('Сад глубин — от первого бутона до четырёх, без жетона', (
    tester,
  ) async {
    await startApp(tester);
    await press(tester, 'Знакомые воды');
    for (final number in [101, 150]) {
      await press(tester, 'Уровни');
      await tapChoice(
        tester,
        find.bySemanticsLabel('Коралловый сад. Уровни 101–150'),
      );
      await tapChoice(tester, levelChoice(number));
      final g = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
      expect(g.puzzle.title, 'Уровень $number');
      expectFieldArtwork(number == 101 ? 'coral-garden-01' : 'coral-garden-05');
      final star = find.bySemanticsLabel(RegExp('^Звёздочка'));
      expect(star, findsOneWidget);
      Finder flowers(String kind) => find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image == AssetImage('assets/depths/rose-$kind.webp'),
      );
      expect(flowers('bud'), findsNWidgets(number == 101 ? 1 : 4));
      if (number == 101) {
        for (int i = 1; i <= 2; i++) {
          await tapChoice(tester, star);
          await tapChoice(tester, find.bySemanticsLabel(RegExp('^Крабик ')));
          expect(g.bridgeCount, i);
          expect(flowers('open'), findsOneWidget);
        }
      }
      await press(tester, 'Правила');
      expect(find.text(Feature.star.rule), findsOneWidget);
      await press(tester, 'Понятно');
      await goHome(tester);
    }
  }, variant: desktop);

  testWidgets('две пустых бухты сохраняют партию и режим при возврате', (
    tester,
  ) async {
    await startApp(tester);
    await skipTutorial(tester);
    await tapChoice(tester, jelly(1));
    await tapChoice(tester, jelly(2));
    final game = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
    await tapControl(tester, 'Меню партии');
    expect(find.bySemanticsLabel('Знакомые воды'), findsOneWidget);
    await tapControl(tester, 'На главную');
    await press(tester, 'Уровни');
    await press(tester, 'Знакомые воды');
    for (final title in ['Шёлковый фьорд', 'Янтарный лес']) {
      await tapChoice(tester, find.bySemanticsLabel('$title. Скоро'));
      expect(find.text(title), findsOneWidget);
      expect(find.text('Здесь пока нет уровней'), findsOneWidget);
      await tester.tap(find.byType(GlassIconButton));
      await tester.pumpAndSettle();
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(glassControl('Продолжить'), findsNothing);
    expect(find.text('Уровень 1'), findsNothing);
    await press(tester, 'Неизведанные глубины');
    await press(tester, 'Продолжить');
    expect(tester.widget<OceanBoard>(find.byType(OceanBoard)).game, same(game));
    expect(game.bridgeCount, 1);
  }, variant: desktop);

  testWidgets('значок меню сохраняет доступное имя без подсказки', (
    tester,
  ) async {
    await startApp(tester);
    await skipTutorial(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await tester.pump();

    final menu = find.bySemanticsLabel('Меню партии');
    expect(
      tester
          .getSemantics(menu)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    final at = tester.getCenter(menu);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: at);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Меню партии'), findsNothing);
    await mouse.removePointer();

    final touch = await tester.startGesture(at);
    await tester.pump(const Duration(milliseconds: 140));
    await tester.pump(const Duration(seconds: 2));
    final scale = find.ancestor(
      of: menu,
      matching: find.byWidgetPredicate(
        (widget) => widget is Transform && !widget.transformHitTests,
      ),
    );
    expect(
      tester.widget<Transform>(scale).transform.storage[0],
      closeTo(.96, .001),
    );
    expect(find.text('Меню партии'), findsNothing);
    expect(find.text('Пауза'), findsNothing);
    await touch.cancel();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    expect(scale, findsNothing);
    await tapControl(tester, 'Меню партии');
    expect(find.bySemanticsLabel('Вернуться к игре'), findsOneWidget);
    expect(find.text('Вернуться к игре'), findsNothing);
    expect(find.text('На весь экран'), findsNothing);
  }, variant: desktop);

  testWidgets('правила открываются над полем и сохраняют ход и выбор', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    await skipTutorial(tester);

    final rules = find.bySemanticsLabel('Правила');
    final button = tester.getRect(rules);
    expect(button.right, closeTo(346, .1));
    expect(tester.getTopLeft(jelly(1)).dy - button.bottom, closeTo(50, .1));

    for (final number in [1, 2, 3]) {
      await tester.tap(jelly(number));
      await tester.pumpAndSettle();
    }
    OceanBoard board() => tester.widget<OceanBoard>(find.byType(OceanBoard));
    final game = board().game;
    expect(game.bridgeCount, 1);
    expect(board().selected, 2);

    await tapControl(tester, 'Правила');
    expect(find.text('Правила игры'), findsOneWidget);
    expect(find.text('Кого можно соединить?'), findsOneWidget);
    expect(find.text('Пройти обучение'), findsNothing);
    await tapControl(tester, 'Закрыть правила');
    expect(find.text('Правила игры'), findsNothing);
    expect(board().game, same(game));
    expect(game.bridgeCount, 1);
    expect(board().selected, 2);
  }, variant: desktop);

  testWidgets(
    'обучение открывается из игры и ведёт на уровень 1 без подсчёта подсказок',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await startApp(tester);
      expect(levelPickerEnabled(tester), isFalse);
      await press(tester, 'Играть');

      expect(find.text('Обучение'), findsOneWidget);
      expect(find.text('Познакомь медуз'), findsOneWidget);
      expect(find.textContaining('Задача 1 из'), findsNothing);
      expect(
        tester
            .widget<LagoonButton>(
              find.widgetWithText(LagoonButton, 'Подсказка'),
            )
            .glass,
        isTrue,
      );
      expect(
        tester
            .widget<LagoonButton>(find.widgetWithText(LagoonButton, 'Заново'))
            .glass,
        isFalse,
      );

      Game game() => tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
      Future<void> connect(int first, int second) async {
        await tapChoice(tester, jelly(first));
        await tapChoice(tester, jelly(second));
      }

      Future<void> remove(int first, int second) => tapChoice(
        tester,
        find.bySemanticsLabel(
          'Связь между медузами $first и $second. Убрать одно соединение',
        ),
      );

      expect(find.textContaining('Начни с нажатия'), findsNothing);
      await press(tester, 'Подсказка');
      expect(find.text('Начни с нажатия на медузу.'), findsOneWidget);
      await connect(2, 1);
      await press(tester, 'Дальше');

      await connect(2, 3);
      await press(tester, 'Правила');
      expect(find.text('Когда победа?'), findsOneWidget);
      await tapControl(tester, 'Закрыть правила');
      expect(game().bridgeCount, 1);
      await press(tester, 'Заново');
      expect(find.text('Сколько ещё нужно?'), findsOneWidget);
      expect(game().bridgeCount, 0);
      await connect(2, 3);
      await connect(2, 3);
      await connect(2, 1);
      await press(tester, 'Дальше');

      expect(game().completeJellyfish, 4);
      expect(game().won, isFalse);
      await press(tester, 'Подсказка');
      await press(tester, 'Ещё подсказка');
      await remove(3, 4);
      expect(find.textContaining('Линия снята'), findsOneWidget);
      await tapControl(tester, 'Отменить ход');
      expect(game().bridgeCount, 3);
      await remove(1, 2);
      await remove(3, 4);
      await connect(1, 3);
      await connect(2, 4);
      expect(game().won, isTrue);
      expect(find.text('Вся компания в сборе!'), findsOneWidget);
      expect(find.text('Подсказки по запросу'), findsNothing);
      await press(tester, 'К уровню 1');
      expect(game().puzzle.title, 'Уровень 1');
      await goHome(tester);
      expect(levelPickerEnabled(tester), isTrue);
      expect(tester.takeException(), isNull);
    },
    variant: desktop,
  );

  testWidgets('из старого прохождения сохраняется только отметка обучения', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('jellyfish_friends/progress'),
          (call) async => call.method == 'load'
              ? '{"version":1,"tutorialSeen":true,"visited":[0],"games":[[["connect",0,1]]]}'
              : null,
        );
    await startApp(tester);
    expect(levelPickerEnabled(tester), isTrue);
    await press(tester, 'Играть');
    final game = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
    expect(game.puzzle, same(levels.first));
    expect(game.canUndo, isFalse);
  }, variant: desktop);

  testWidgets('сохранение второй версии восстанавливает только прежние поля', (
    tester,
  ) async {
    final games = List.generate(
      50,
      (i) => [
        ['connect', 0, 1],
      ],
    );
    final saved = jsonEncode({
      'version': 2,
      'tutorialSeen': true,
      'visited': [49, 45, 0],
      'games': games,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('jellyfish_friends/progress'),
          (call) async => call.method == 'load' ? saved : null,
        );
    await startApp(tester);
    await press(tester, 'Продолжить');
    Game game() => tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
    expect(game().puzzle, same(levels[49]));
    expect(game().bridgeCount, 1);
    for (final number in [1, 46]) {
      await chooseField(tester, 'Уровень $number');
      expect(game().canUndo, isFalse);
    }
  }, variant: desktop);

  testWidgets('последняя ракушка первой бухты ведёт к переходу на мелководье', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    await skipTutorial(tester);
    await chooseField(tester, 'Уровень 50');
    for (final (first, second) in [
      (1, 2),
      (2, 3),
      (2, 3),
      (3, 4),
      (3, 4),
      (3, 6),
      (4, 9),
      (5, 8),
      (5, 8),
      (7, 8),
      (8, 9),
    ]) {
      await tapChoice(tester, jelly(first));
      await tapChoice(tester, jelly(second));
    }
    await press(tester, 'Следующий уровень');
    final board = tester.widget<OceanBoard>(find.byType(OceanBoard));
    expect(board.game.puzzle, same(levels[50]));
    expect(board.backdrop, OceanBackdrop.seaGlass);
    expectFieldArtwork('sea-glass-05');
  }, variant: desktop);

  testWidgets('прогресс и отмена восстанавливаются после перезапуска', (
    tester,
  ) async {
    String? saved;
    const channel = MethodChannel('jellyfish_friends/progress');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'load') return saved;
          if (call.method == 'save') saved = call.arguments as String;
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await startApp(tester);
    await skipTutorial(tester);
    await tester.tap(jelly(1));
    await tester.tap(jelly(2));
    await tester.pumpAndSettle();
    expect(
      tester.widget<OceanBoard>(find.byType(OceanBoard)).game.bridgeCount,
      1,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const JellyfishFriends());
    await tester.pumpAndSettle();
    await press(tester, 'Продолжить');
    final game = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
    expect(game.bridgeCount, 1);
    await tapControl(tester, 'Отменить ход');
    expect(game.bridgeCount, 0);
  }, variant: desktop);

  testWidgets('пропуск запоминается, а правила запускают повтор обучения', (
    tester,
  ) async {
    await startApp(tester);
    await skipTutorial(tester);
    await goHome(tester);
    await press(tester, 'Играть');
    expect(find.text('Обучение'), findsNothing);
    final board = tester.widget<OceanBoard>(find.byType(OceanBoard));
    await tester.tap(jelly(1));
    await tester.tap(jelly(2));
    await tester.pumpAndSettle();
    await goHome(tester);
    await press(tester, 'Правила');
    await press(tester, 'Пройти обучение');
    expect(find.text('Обучение'), findsOneWidget);
    await press(tester, 'Пропустить');
    await press(tester, 'Продолжить');
    expect(
      tester.widget<OceanBoard>(find.byType(OceanBoard)).game,
      same(board.game),
    );
  }, variant: desktop);

  testWidgets('старт, правила, бухты и ракушки доступны на узком экране', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);

    final levelsButton = glassControl('Уровни');
    final playButton = glassControl('Играть');
    final rulesButton = glassControl('Правила');
    expect(find.byType(OceanBoard), findsNothing);
    expect(
      tester.getCenter(levelsButton).dx,
      lessThan(tester.getCenter(playButton).dx),
    );
    expect(tester.getCenter(playButton).dx, closeTo(160, .5));
    expect(
      tester.getCenter(playButton).dx,
      lessThan(tester.getCenter(rulesButton).dx),
    );
    expect(tester.getSize(levelsButton), const Size.square(64));
    expect(tester.getSize(playButton), const Size.square(84));
    expect(tester.getSize(rulesButton), const Size.square(64));
    await press(tester, 'Правила');
    expect(find.text('Правила игры'), findsOneWidget);
    expect(find.text('Что значит число на жемчужине?'), findsOneWidget);
    await tapControl(tester, 'Закрыть правила');
    await skipTutorial(tester);
    await goHome(tester);
    await press(tester, 'Уровни');
    expect(find.bySemanticsLabel('Выбрать бухту'), findsOneWidget);
    expect(
      find.image(
        const AssetImage('assets/level_picker/sandy-cove-aquarium.webp'),
      ),
      findsWidgets,
    );
    double previousBottom = 0;
    for (final pack in LevelPack.values) {
      final button = cove(pack);
      expect(button, findsOneWidget);
      expect(
        find.text('${pack.firstLevel + 1}–${pack.endLevel}'),
        findsOneWidget,
      );
      final rect = tester.getRect(button);
      expect(rect.width, 300);
      expect(rect.height, closeTo(129, .01));
      if (previousBottom > 0) {
        expect(rect.top - previousBottom, closeTo(27, .01));
      }
      expect(rect.top, greaterThanOrEqualTo(previousBottom - .01));
      expect(rect.bottom, lessThanOrEqualTo(640));
      previousBottom = rect.bottom;
    }
    const reef = AssetImage('assets/level_picker/aquariums-wide.webp');
    const square = AssetImage('assets/level_picker/aquariums-square.webp');
    expect(find.image(reef), findsNothing);
    expect(find.image(square), findsOneWidget);
    tester.view.physicalSize = const Size(850, 864);
    await tester.pumpAndSettle();
    expect(find.image(square), findsOneWidget);
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pumpAndSettle();
    expect(find.image(reef), findsOneWidget);
    for (final pack in LevelPack.values) {
      final rect = tester.getRect(cove(pack));
      expect(rect.center.dx, closeTo(640, .01));
      expect(rect.width, 367);
      expect(rect.bottom, lessThanOrEqualTo(720));
    }
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(find.image(reef), findsNothing);
    final header = tester.getTopLeft(find.text('Выбрать бухту'));
    for (final title in ['Шёлковый фьорд', 'Янтарный лес']) {
      final tank = find.bySemanticsLabel('$title. Скоро');
      await tester.ensureVisible(tank);
      await tester.pumpAndSettle();
      final position = tester.getTopLeft(tank);
      expect(tester.getSize(tank), const Size(300, 129));
      expect(tester.getTopLeft(find.text('Выбрать бухту')), header);
      await tapChoice(tester, tank);
      expect(find.text(title), findsOneWidget);
      expect(find.text('Здесь пока нет уровней'), findsOneWidget);
      await tester.tap(find.byType(GlassIconButton));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tank), position);
    }
    await tapChoice(tester, cove(LevelPack.coralGarden));
    expect(find.text('Коралловый сад'), findsOneWidget);
    expect(glassControl('Играть'), findsNothing);
    expect(glassControl('Продолжить'), findsNothing);
    expect(find.text('Не начат'), findsNothing);
    expect(find.bySemanticsLabel('Уровень 61. Не начат'), findsOneWidget);
    Finder shellArt(int number) =>
        find.descendant(of: levelChoice(number), matching: find.byType(Image));
    final first = tester.getCenter(shellArt(61));
    final middle = tester.getCenter(shellArt(62));
    final third = tester.getCenter(shellArt(63));
    final secondRow = tester.getCenter(shellArt(64));
    final last = tester.getCenter(shellArt(70));
    expect(first.dy, middle.dy);
    expect(middle.dy, third.dy);
    expect(secondRow.dy, greaterThan(first.dy));
    expect(secondRow.dx, closeTo(first.dx, .5));
    expect(last.dx, closeTo(middle.dx, .5));
    expect(tester.getSize(shellArt(61)).width, greaterThanOrEqualTo(75));
    expect(
      tester.getRect(shellArt(62)).left - tester.getRect(shellArt(61)).right,
      greaterThanOrEqualTo(12),
    );
    expect(find.text('70'), findsOneWidget);
    await tapControl(tester, 'Назад');
    expect(find.bySemanticsLabel('Выбрать бухту'), findsOneWidget);
    await tester.ensureVisible(find.bySemanticsLabel('Назад'));
    await tester.tap(find.bySemanticsLabel('Назад'));
    await tester.pumpAndSettle();
    expect(glassControl('Играть'), findsOneWidget);

    await chooseField(tester, 'Уровень 2');
    expect(find.byType(OceanBoard), findsOneWidget);
    expect(find.text('Уровень 2'), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('памятка показывает все четыре правила и открывает обучение', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    await press(tester, 'Правила');

    expect(find.text('Что значит число на жемчужине?'), findsOneWidget);
    expect(
      find.text(
        'Столько щупалец медуза готова протянуть новым друзьям. '
        'Каждая дружеская связь занимает по одному щупальцу у обеих медуз.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Между двумя соседними медузами можно наладить до двух связей.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Нажми на связь, чтобы убрать одну линию. Кнопка со стрелкой отменяет последний ход.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('по связям до любой другой.'), findsOneWidget);

    await press(tester, 'Пройти обучение');
    expect(find.text('Познакомь медуз'), findsOneWidget);
    await press(tester, 'Пропустить');
    expect(glassControl('Играть'), findsOneWidget);
    expect(levelPickerEnabled(tester), isTrue);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets(
    'просмотр правил и выход из урока оставляют выбор уровня закрытым',
    (tester) async {
      await startApp(tester);
      await press(tester, 'Правила');
      await tapControl(tester, 'Закрыть правила');
      expect(levelPickerEnabled(tester), isFalse);
      await press(tester, 'Играть');
      expect(find.text('Обучение'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(levelPickerEnabled(tester), isFalse);
      await press(tester, 'Играть');
      expect(find.text('Обучение'), findsOneWidget);
      await press(tester, 'Пропустить');
      expect(
        tester.widget<OceanBoard>(find.byType(OceanBoard)).game.puzzle.title,
        'Уровень 1',
      );
    },
    variant: desktop,
  );

  testWidgets('ракушки и продолжение используют историю текущей сессии', (
    tester,
  ) async {
    await startApp(tester);
    await skipTutorial(tester);
    final board = find.byType(OceanBoard);
    final first = tester.widget<OceanBoard>(board);
    expect(first.game.puzzle.title, 'Уровень 1');

    await tester.tap(jelly(1));
    await tester.pumpAndSettle();
    await tester.tap(jelly(2));
    await tester.pumpAndSettle();
    expect(first.game.bridgeCount, 1);

    await goHome(tester);
    await press(tester, 'Уровни');
    await tapChoice(tester, cove(LevelPack.sandyCove));
    expect(find.bySemanticsLabel('Уровень 1. Начат'), findsOneWidget);
    expect(glassControl('Продолжить'), findsNothing);
    await tapControl(tester, 'Назад');
    await tapControl(tester, 'Назад');
    expect(glassControl('Продолжить'), findsOneWidget);
    expect(find.byType(OceanBoard), findsNothing);

    await chooseField(tester, 'Уровень 61');
    expect(tester.widget<OceanBoard>(board).game.puzzle.title, 'Уровень 61');
    await goHome(tester);
    expect(glassControl('Продолжить'), findsOneWidget);
    expect(find.text('Уровень 1'), findsOneWidget);
    expectStartArtwork('pearl-bubble-wide');
    await press(tester, 'Продолжить');
    expect(tester.widget<OceanBoard>(board).game, same(first.game));
    expect(tester.widget<OceanBoard>(board).backdrop, first.backdrop);
    expect(first.game.bridgeCount, 1);
    await tapControl(tester, 'Отменить ход');
    expect(first.game.bridgeCount, 0);
  }, variant: desktop);

  testWidgets(
    'иллюстрация главной соответствует цели «Играть» и «Продолжить»',
    (tester) async {
      const phone = Size(390, 844);
      const wide = Size(1440, 900);
      tester.view.physicalSize = phone;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await startApp(tester);
      expectStartArtwork('pearl-bubble');

      await skipTutorial(tester);
      await chooseField(tester, 'Уровень 61');
      await goHome(tester);
      expectStartArtwork('pearl-bubble');
      await press(tester, 'Играть');
      final board = find.byType(OceanBoard);
      expect(tester.widget<OceanBoard>(board).game.puzzle, same(levels.first));

      for (final (number, scene) in [
        (50, 'pearl-bubble'),
        (51, 'moon-pearl'),
        (60, 'moon-pearl'),
        (61, 'first-bud'),
      ]) {
        await chooseField(tester, 'Уровень $number');
        await tapChoice(tester, jelly(1));
        await tapChoice(tester, jelly(2));
        await goHome(tester);
        expect(find.text('Уровень $number'), findsOneWidget);
        for (final (size, artwork) in [(wide, '$scene-wide'), (phone, scene)]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expectStartArtwork(artwork);
          for (final label in ['Уровни', 'Продолжить', 'Правила']) {
            expect(glassControl(label).hitTestable(), findsOneWidget);
          }
          expect(
            tester.getRect(find.text('Уровень $number')).bottom,
            lessThanOrEqualTo(size.height),
          );
        }
        await press(tester, 'Продолжить');
        expect(
          tester.widget<OceanBoard>(board).game.puzzle,
          same(levels[number - 1]),
        );
      }
    },
    variant: desktop,
  );

  testWidgets('размер учитывает свободное место на плотном поле', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    await skipTutorial(tester);
    final spaciousSize = tester.getSize(jelly(1)).width;

    await chooseField(tester, 'Уровень 68');
    final size = tester.getSize(jelly(4)).width;
    final distance =
        (tester.getCenter(jelly(4)) - tester.getCenter(jelly(8))).distance;
    expect(size, lessThan(spaciousSize));
    expect(size * 1.14, lessThan(distance));
  }, variant: desktop);

  test('каждая бухта повторяет свой цикл фонов с первого уровня', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();
    for (final (pack, prefix, order) in [
      (LevelPack.sandyCove, 'sandy-cove', '23145'),
      (LevelPack.seaGlass, 'sea-glass', '53214'),
      (LevelPack.coralGarden, 'coral-garden', '12435'),
    ]) {
      for (var level = pack.firstLevel; level < pack.endLevel; level++) {
        final file = LevelPack.forLevel(level).backgroundAsset(level);
        final number = order[(level - pack.firstLevel) % order.length];
        expect(file, endsWith('/$prefix-0$number.webp'));
        expect(assets, contains(file));
      }
    }
  });

  testWidgets('выбор уровня открывает его фон и персонажа бухты', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    await skipTutorial(tester);

    OceanBackdrop currentBackdrop() =>
        tester.widget<OceanBoard>(find.byType(OceanBoard)).backdrop;
    final first = currentBackdrop();
    expectFieldArtwork('sandy-cove-02');

    await chooseField(tester, 'Уровень 50');
    expectFieldArtwork('sandy-cove-05');
    expect(currentBackdrop(), OceanBackdrop.sunnyCove);
    await chooseField(tester, 'Уровень 51');
    expectFieldArtwork('sea-glass-05');
    expect(currentBackdrop(), OceanBackdrop.seaGlass);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image && widget.image == OceanBackdrop.seaGlass.dome,
      ),
      findsWidgets,
    );
    await chooseField(tester, 'Уровень 61');
    expectFieldArtwork('coral-garden-01');
    expect(currentBackdrop(), OceanBackdrop.coralGarden);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image == OceanBackdrop.coralGarden.tentacle,
      ),
      findsWidgets,
    );
    await chooseField(tester, 'Уровень 70');
    expectFieldArtwork('coral-garden-05');
    expect(currentBackdrop(), OceanBackdrop.coralGarden);

    await chooseField(tester, 'Уровень 1');
    expect(currentBackdrop(), first);
    expectFieldArtwork('sandy-cove-02');
  }, variant: desktop);

  testWidgets('выбор, отмена выбора, двойная связь и удаление на телефоне', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);
    await skipTutorial(tester);
    await chooseField(tester, 'Уровень 50');

    final undo = glassControl('Отменить ход');
    final menu = glassControl('Меню партии');
    expect(tester.getSize(undo), const Size.square(65));
    expect(tester.getSize(menu), const Size.square(65));
    expect(tester.getCenter(undo).dx, lessThan(tester.getCenter(menu).dx));

    await tester.tap(jelly(2));
    await tester.pumpAndSettle();
    expect(tester.widget<OceanBoard>(find.byType(OceanBoard)).selected, 1);
    expect(find.text('Теперь нажми на соседнюю медузу.'), findsNothing);
    await tester.tap(jelly(2));
    await tester.pumpAndSettle();
    expect(
      find.text('Нажми на медузу, чтобы вытянуть щупальце.'),
      findsNothing,
    );

    for (var connection = 0; connection < 2; connection++) {
      await tester.tap(jelly(2));
      await tester.pumpAndSettle();
      await tester.tap(jelly(3));
      await tester.pumpAndSettle();
    }
    expect(
      find.bySemanticsLabel('Медуза 2. Число 3. Свободных щупалец 1'),
      findsOneWidget,
    );
    final bridge = find.bySemanticsLabel(
      'Связь между медузами 2 и 3. Убрать одно соединение',
    );
    await tester.tap(bridge);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Медуза 2. Число 3. Свободных щупалец 2'),
      findsOneWidget,
    );
    await tapControl(tester, 'Меню партии');
    await tapControl(tester, 'Начать заново');
    expect(bridge, findsNothing);
    await tapControl(tester, 'Отменить ход');
    expect(bridge, findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('недоступная медуза со свободным щупальцем перехватывает выбор', (
    tester,
  ) async {
    await startApp(tester);
    await skipTutorial(tester);
    await chooseField(tester, 'Уровень 50');

    OceanBoard board() => tester.widget<OceanBoard>(find.byType(OceanBoard));

    Future<void> tapJelly(int number) async {
      await tester.tap(jelly(number));
      await tester.pumpAndSettle();
    }

    await tapJelly(4);
    await tapJelly(2);
    expect(board().selected, 1);
    expect(board().game.bridges, isEmpty);
    expect(board().game.canUndo, isFalse);

    for (var connection = 0; connection < 2; connection++) {
      if (board().selected == null) await tapJelly(2);
      await tapJelly(3);
      expect(board().selected, isNull);
    }
    await tapJelly(2);
    await tapJelly(3);
    expect(board().selected, 2);
    expect(board().game.bridges, {(from: 1, to: 2): 2});
    await tapJelly(4);
    expect(board().selected, isNull);
    expect(board().game.bridges, {(from: 1, to: 2): 2, (from: 2, to: 3): 1});

    await tapJelly(2);
    await tapJelly(1);
    await tapJelly(4);
    await tapJelly(1);
    expect(board().selected, 3);
  }, variant: desktop);

  for (final (level, style, disconnected) in const [
    (1, 'ceramic', <(int, int, int)>[]),
    (
      51,
      'lagoon',
      [
        (1, 9, 1),
        (2, 4, 2),
        (3, 6, 1),
        (4, 5, 1),
        (6, 8, 2),
        (7, 8, 2),
        (7, 10, 2),
        (10, 11, 2),
      ],
    ),
    (
      61,
      'honey',
      [
        (1, 8, 1),
        (2, 5, 2),
        (3, 4, 1),
        (3, 7, 1),
        (4, 12, 2),
        (5, 9, 2),
        (6, 13, 2),
        (7, 11, 1),
        (10, 14, 1),
        (11, 12, 1),
        (12, 13, 1),
        (13, 14, 1),
      ],
    ),
  ]) {
    testWidgets(
      'уровень $level использует лица своей бухты и обновляет их после хода',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await startApp(tester);
        await skipTutorial(tester);
        await chooseField(tester, 'Уровень $level');

        void expectFace(int number, JellyEmotion emotion, String spoken) {
          expect(expression(tester, number), spoken);
          expect(
            find.descendant(
              of: jelly(number),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Image &&
                    widget.image ==
                        AssetImage('assets/faces/$style-${emotion.name}.webp'),
              ),
            ),
            findsOneWidget,
          );
        }

        expectFace(1, JellyEmotion.sad, 'Грустит');
        final firstJelly = jelly(1);
        {
          final face = find.descendant(
            of: firstJelly,
            matching: find.image(
              AssetImage('assets/faces/$style-sad.webp'),
            ),
          );
          expect(tester.getSize(face), Size(100, level == 61 ? 72 : 75));
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures();
          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(seconds: 5));
          await tester.pump(const Duration(milliseconds: 90));
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is ClipPath &&
                  w.clipper.runtimeType.toString() == '_EyeClip',
            ),
            findsNWidgets(3),
          );
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          await tester.pumpAndSettle();
        }
        final stamp = find.descendant(
          of: firstJelly,
          matching: find.byType(CeramicStamp),
        );
        expect(tester.widget<CeramicStamp>(stamp).text, '1');
        final jellyCenter = tester.getCenter(firstJelly);
        final stampCenter = tester.getCenter(stamp);
        expect(stampCenter.dx, greaterThan(jellyCenter.dx));
        expect(stampCenter.dy, lessThan(jellyCenter.dy));

        Future<void> connect(int first, int second) async {
          await tester.tap(jelly(first));
          await tester.pump();
          await tester.tap(jelly(second));
          await tester.pumpAndSettle();
        }

        await connect(1, 2);
        expectFace(1, JellyEmotion.joyful, 'Радуется');
        expectFace(2, JellyEmotion.calm, 'Спокойна');
        expectFace(3, JellyEmotion.sad, 'Грустит');
        await tapControl(tester, 'Отменить ход');
        expectFace(1, JellyEmotion.sad, 'Грустит');

        // The introductory puzzle cannot form separate companies.
        if (disconnected.isEmpty) return;
        for (final (first, second, count) in disconnected) {
          for (var i = 0; i < count; i++) {
            await connect(first, second);
          }
        }
        expect(
          find.text(
            'Получилось несколько компаний. Освободи щупальца и соедини группы.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('медуз готовы'), findsNothing);
        final board = tester.widget<OceanBoard>(find.byType(OceanBoard));
        for (var number = 1; number <= board.game.emotions.length; number++) {
          expectFace(number, JellyEmotion.confused, 'В замешательстве');
        }
        await tapControl(tester, 'Отменить ход');
        final (first, _, _) = disconnected.last;
        expectFace(first, JellyEmotion.calm, 'Спокойна');
        expect(tester.widget<CeramicStamp>(stamp).text, '1');
      },
      variant: desktop,
    );
  }
  testWidgets('узкий Android сохраняет короткую двойную связь при повороте', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester);

    await skipTutorial(tester);
    await chooseField(tester, 'Уровень 68');
    final board = find.byType(OceanBoard);
    final game = tester.widget<OceanBoard>(board).game;
    expect(tester.getSize(board).width, 308);
    final size = tester.getSize(jelly(4)).width;
    final stepX = tester.getCenter(jelly(4)).dx - tester.getCenter(jelly(3)).dx;
    final stepY = tester.getCenter(jelly(8)).dy - tester.getCenter(jelly(4)).dy;
    expect(stepX, closeTo(308 / 5.55, .1));
    expect(stepY, greaterThan(stepX));
    expect(
      tester.getCenter(jelly(19)).dy - tester.getCenter(jelly(15)).dy,
      closeTo(stepY, .1),
    );
    expect(size, greaterThan(43));
    expect(stepX - size, greaterThanOrEqualTo(11.9));

    for (var lane = 0; lane < 2; lane++) {
      await tester.tap(jelly(4));
      await tester.tap(jelly(8));
      await tester.pumpAndSettle();
    }
    expect(game.bridgeCount, 2);

    tester.view.physicalSize = const Size(568, 320);
    await tester.pumpAndSettle();
    expect(find.textContaining('Поверни телефон'), findsOneWidget);
    expect(board, findsNothing);
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(tester.widget<OceanBoard>(board).game, same(game));
    expect(game.bridgeCount, 2);
    await tester.tap(
      find.bySemanticsLabel(
        'Связь между медузами 4 и 8. Убрать одно соединение',
      ),
    );
    await tester.pumpAndSettle();
    expect(game.bridgeCount, 1);

    await tapControl(tester, 'Меню партии');
    await tapControl(tester, 'Вернуться к игре');
    expect(tester.widget<OceanBoard>(board).game, same(game));
    expect(tester.takeException(), isNull);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('улыбка появляется на стыке, ход и отмена доступны сразу', (
    tester,
  ) async {
    await startApp(tester);
    await skipTutorial(tester);
    await chooseField(tester, 'Уровень 1');
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await tester.pump();

    Finder face(JellyEmotion emotion) => find.descendant(
      of: jelly(1),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image ==
                AssetImage('assets/faces/ceramic-${emotion.name}.webp'),
      ),
    );
    Future<void> connect() async {
      await tester.tap(jelly(1));
      await tester.pump();
      await tester.tap(jelly(2));
      await tester.pump();
    }

    await connect();
    final game = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
    expect(game.emotions.first, JellyEmotion.joyful);
    expect(game.canUndo, isTrue);
    await tester.pump(const Duration(milliseconds: 550));
    expect(face(JellyEmotion.sad), findsOneWidget);
    expect(face(JellyEmotion.joyful), findsNothing);
    await tester.pump(const Duration(milliseconds: 30));
    expect(face(JellyEmotion.joyful), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Отменить ход'));
    await tester.pump();
    await connect();
    await tester.tap(find.bySemanticsLabel('Отменить ход'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 740));
    expect(face(JellyEmotion.sad), findsOneWidget);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    await connect();
    expect(face(JellyEmotion.joyful), findsOneWidget);
  }, variant: desktop);

  testWidgets('на всём поле между морганиями проходит не меньше пяти секунд', (
    tester,
  ) async {
    await startApp(tester);
    await skipTutorial(tester);
    await chooseField(tester, 'Уровень 1');
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await tester.pump();
    await tester.pump();

    Finder eyes(int number) => find.descendant(
      of: jelly(number),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is ClipPath &&
            widget.clipper.runtimeType.toString() == '_EyeClip',
      ),
    );
    final count = tester
        .widget<OceanBoard>(find.byType(OceanBoard))
        .game
        .puzzle
        .jellyfish
        .length;
    List<int> blinking() => [
      for (var number = 1; number <= count; number++)
        if (eyes(number).evaluate().isNotEmpty) number,
    ];

    await tester.pump(const Duration(milliseconds: 4999));
    expect(blinking(), isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 90));
    final first = blinking().single;
    expect(eyes(first), findsNWidgets(3));
    await tester.pump(const Duration(milliseconds: 91));
    expect(blinking(), isEmpty);
    await tester.pump(const Duration(milliseconds: 4999));
    expect(blinking(), isEmpty);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 90));
    expect(blinking().single, isNot(first));

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    expect(blinking(), isEmpty);
    await tester.pump(const Duration(seconds: 10));
    expect(blinking(), isEmpty);
  }, variant: desktop);

  testWidgets(
    'компании подсвечиваются на стыке, окно открывается после победного блика',
    (tester) async {
      await startApp(tester);
      await skipTutorial(tester);
      await chooseField(tester, 'Уровень 51');
      final game = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
      Finder effect(String name) => find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter.runtimeType.toString() == name,
      );
      final companies = effect('_CompanyPainter');
      final victory = effect('_VictoryPainter');
      Future<void> connect(int first, int second) async {
        await tester.tap(jelly(first));
        await tester.pump();
        await tester.tap(jelly(second));
        await tester.pump();
      }

      for (final (first, second, count) in [
        (1, 9, 1),
        (2, 4, 2),
        (3, 6, 1),
        (4, 5, 1),
        (6, 8, 2),
        (7, 8, 2),
        (7, 10, 2),
        (10, 11, 1),
      ]) {
        for (var line = 0; line < count; line++) {
          await connect(first, second);
        }
      }
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pump();
      await connect(10, 11);
      expect(game.companies, hasLength(3));
      await tester.pump(const Duration(milliseconds: 550));
      expect(companies, findsNothing);
      await tester.pump(const Duration(milliseconds: 40));
      expect(companies, findsOneWidget);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      expect(companies, findsOneWidget);
      for (final (first, second) in [(1, 9), (2, 4), (7, 10)]) {
        await tester.tap(
          find.bySemanticsLabel(
            'Связь между медузами $first и $second. Убрать одно соединение',
          ),
        );
        await tester.pump();
      }
      expect(companies, findsNothing);
      await connect(1, 2);
      await connect(9, 10);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pump();
      await connect(4, 7);
      expect(game.won, isTrue);
      expect(find.text('Уровень пройден!'), findsNothing);
      expect(find.text('Следующий уровень'), findsNothing);
      await tester.pump(const Duration(milliseconds: 550));
      expect(victory, findsNothing);
      await tester.pump(const Duration(milliseconds: 40));
      expect(victory, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1490));
      expect(victory, findsOneWidget);
      expect(find.text('Уровень пройден!'), findsNothing);
      expect(find.text('Следующий уровень'), findsNothing);
      await tester.pump(const Duration(milliseconds: 20));
      expect(victory, findsNothing);
      expect(find.text('Уровень пройден!'), findsOneWidget);
      expect(find.text('Следующий уровень'), findsOneWidget);
      expect(find.bySemanticsLabel('Отменить ход'), findsNothing);
      expect(find.bySemanticsLabel('Меню партии'), findsNothing);
      expect(find.bySemanticsLabel('Начать заново'), findsOneWidget);
      expect(find.bySemanticsLabel('На главную'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Начать заново'));
      await tester.pump();
      expect(game.bridgeCount, 0);
      expect(find.text('Уровень пройден!'), findsNothing);
      expect(find.bySemanticsLabel('Меню партии'), findsOneWidget);
      expect(victory, findsNothing);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      await tapControl(tester, 'Отменить ход');
      expect(game.won, isTrue);
      expect(victory, findsNothing);
      expect(find.text('Уровень пройден!'), findsOneWidget);

      await tapControl(tester, 'На главную');
      expect(find.byType(OceanBoard), findsNothing);
      await chooseField(tester, 'Уровень 51');
      expect(find.text('Уровень пройден!'), findsOneWidget);
      await press(tester, 'Следующий уровень');
      expectFieldArtwork('sea-glass-03');
      expect(
        tester.widget<OceanBoard>(find.byType(OceanBoard)).game.puzzle,
        same(levels[51]),
      );
      expect(find.text('Уровень пройден!'), findsNothing);
    },
    variant: desktop,
  );

  testWidgets(
    'на стыке покачиваются только четыре медузы из двух объединённых пар',
    (tester) async {
      await startApp(tester);
      await skipTutorial(tester);
      await chooseField(tester, 'Уровень 50');
      Future<void> connect(int first, int second) async {
        await tester.tap(jelly(first));
        await tester.pump();
        await tester.tap(jelly(second));
        await tester.pump();
      }

      double verticalShift(int number) => tester
          .widgetList<Transform>(
            find.descendant(
              of: jelly(number),
              matching: find.byType(Transform),
            ),
          )
          .firstWhere((transform) => transform.transformHitTests)
          .transform
          .storage[13];

      await connect(1, 2);
      await connect(3, 4);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pump();
      await connect(2, 3);
      await tester.pump(const Duration(milliseconds: 580));
      final before = [
        for (var number = 1; number <= 9; number++) verticalShift(number),
      ];
      await tester.pump(const Duration(milliseconds: 170));
      for (var number = 1; number <= 9; number++) {
        final delta = verticalShift(number) - before[number - 1];
        expect(
          delta,
          const {1, 2, 3, 4}.contains(number) ? greaterThan(4) : closeTo(0, .7),
        );
      }
    },
    variant: desktop,
  );

  testWidgets(
    'снятая линия втягивается с текущего кадра, отмена доступна сразу',
    (tester) async {
      await startApp(tester);
      await skipTutorial(tester);
      await chooseField(tester, 'Уровень 68');
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pump();

      const pair = (from: 3, to: 7);
      final game = tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
      final hitbox = find.bySemanticsLabel(
        'Связь между медузами 4 и 8. Убрать одно соединение',
      );
      Future<void> connect() async {
        await tester.tap(jelly(4));
        await tester.pump();
        await tester.tap(jelly(8));
        await tester.pump();
      }

      Finder line(BridgeStrand strand) => find.byKey(ValueKey(strand));
      double progress(BridgeStrand strand) {
        final builder = tester.widget<AnimatedBuilder>(
          find.descendant(
            of: line(strand),
            matching: find.byType(AnimatedBuilder),
          ),
        );
        return (builder.animation as Animation<double>).value;
      }

      await connect();
      await tester.pump(const Duration(milliseconds: 710));
      await connect();
      await tester.pump(const Duration(milliseconds: 400));
      final (first, second) = (
        game.strandsFor(pair).first,
        game.strandsFor(pair).last,
      );
      final halfway = progress(second);
      expect(halfway, inExclusiveRange(0, 1));
      await tester.tap(hitbox);
      await tester.pump();
      expect(game.strandsFor(pair), [first]);
      expect(progress(first), 1);
      expect(progress(second), closeTo(halfway, .01));
      await tester.pump(const Duration(milliseconds: 100));
      expect(progress(second), lessThan(halfway));

      final undo = find.bySemanticsLabel('Отменить ход');
      final tiltedNautilus = find.descendant(
        of: undo,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Transform && widget.transform.storage[1].abs() > .025,
        ),
      );
      final reversing = progress(second);
      await tester.tap(undo);
      await tester.pump();
      expect(game.strandsFor(pair), [first, second]);
      expect(progress(second), closeTo(reversing, .01));
      await tester.pump(const Duration(milliseconds: 100));
      expect(progress(second), greaterThan(reversing));
      expect(tiltedNautilus, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 710));
      expect(progress(second), 1);

      await tester.tap(hitbox);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 510));
      await tester.pump();
      expect(line(second), findsNothing);
      await tester.tap(undo);
      await tester.pump();
      expect(game.strandsFor(pair), [first, second]);
      expect(progress(second), 0);
      await tester.pump(const Duration(milliseconds: 210));
      expect(progress(second), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 710));
      await tester.tap(undo);
      await tester.pump();
      expect(game.strandsFor(pair), [first]);
      await tester.pump(const Duration(milliseconds: 140));
      expect(progress(second), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 510));
      await tester.pump();
      expect(line(second), findsNothing);
      await tester.tap(hitbox);
      await tester.pump();
      expect(hitbox, findsNothing);
      expect(game.strandsFor(pair), isEmpty);
      expect(line(first), findsOneWidget);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      expect(line(first), findsNothing);
      await tester.tap(undo);
      await tester.pump();
      expect(progress(first), 1);
      expect(tiltedNautilus, findsNothing);
    },
    variant: desktop,
  );

  testWidgets(
    'свечение и пузырьки различают выбранную медузу и доступных соседок',
    (tester) async {
      await startApp(tester);
      await skipTutorial(tester);
      await chooseField(tester, 'Уровень 50');
      final before = tester.getCenter(jelly(1));
      await tester.tap(jelly(1));
      await tester.pumpAndSettle();

      Finder effect(int index, {bool bubble = false}) => find.descendant(
        of: jelly(index),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              (bubble ? widget.foregroundPainter : widget.painter).runtimeType
                      .toString() ==
                  '_JellyEffects',
        ),
      );

      expect(effect(1), findsOneWidget);
      expect(effect(2, bubble: true), findsOneWidget);
      expect(effect(7, bubble: true), findsOneWidget);
      expect(effect(3, bubble: true), findsNothing);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      List<double> transforms() => tester
          .widgetList<Transform>(
            find.descendant(of: jelly(1), matching: find.byType(Transform)),
          )
          .expand((transform) => transform.transform.storage)
          .toList();
      final first = transforms();
      await tester.pump(const Duration(milliseconds: 450));
      expect(transforms(), isNot(first));
      expect(tester.getCenter(jelly(1)), before);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pumpAndSettle();
      final still = transforms();
      await tester.pump(const Duration(milliseconds: 600));
      expect(transforms(), still);
    },
    variant: desktop,
  );
}
