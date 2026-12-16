// Run in the isolated build/series-app project. No player data.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/main.dart' show JellyfishFriends;
import 'package:jellyfish_friends/glass_icon_button.dart';

import '../series.dart';
import '../study/recorder.dart';
import '../study/dialogs.dart' show Sheet;
import '../study/screen.dart';
import '../study/series_history.dart';
import '../study/question_codes.dart';
import '../study/themes.dart';
import 'analysis.dart';

class Memory implements StudyPort {
  String? saved;
  @override
  String? read() => saved;
  @override
  void write(String? expected, String value) {
    expect(saved == expected, isTrue);
    saved = value;
  }

  @override
  void download(String name, String text) => throw UnsupportedError('download');
  @override
  Future<String?> pick() async => null;
}

class Session {
  Session(this.t) {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final WidgetTester t;
  final storage = Memory();
  late Recorder r = Recorder(storage, source: seriesHistoryCatalog);
  Future<void> mount({bool restart = false, bool home = false}) async {
    await t.pumpWidget(const SizedBox());
    if (restart) r = Recorder(storage, source: seriesHistoryCatalog);
    await t.pumpWidget(
      JellyfishFriends(
        home: StudyScreen(recorder: r, startAtHome: home),
      ),
    );
    await t.pumpAndSettle();
    expect(r.failedAt, isNull);
  }

  Future<void> tap(Finder f) async {
    expect(f, findsOneWidget);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    expect(f.hitTestable(), findsOneWidget);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> press(String s) => tap(find.text(s));
  Future<void> icon(String s) =>
      tap(find.byWidgetPredicate((w) => w is GlassIconButton && w.label == s));
  Future<void> open(int i) async {
    await icon('Мои результаты');
    if (i ~/ 50 != r.index ~/ 50) {
      await press('Бухты');
      final start = i ~/ 50 * 50;
      await press(
        '${themeFor(r.log.source, start).title} · ${start + 1}–${start + 50}',
      );
    }
    final n = i + 1;
    await tap(
      find.descendant(
        of: find.byType(Results),
        matching: find.byWidgetPredicate(
          (w) => w is Text && w.data?.split(' ').first == n.toString(),
        ),
      ),
    );
    expect(r.index, i);
    expect(r.current.game.puzzle == r.log.latest(i)!.game.puzzle, isTrue);
    expect(r.log.events.last['board'] == series[i].id, isTrue);
    expect(r.log.paused, isEmpty);
  }

  void play({bool firstMove = false}) {
    final graph = BoardAnalysis(r.current.game.puzzle);
    final route = graph.count().first!;
    for (final (i, e) in graph.edges.indexed) {
      for (var j = 0; j < route[i]; j++) {
        r.record('connect', [e.from, e.to]);
        if (firstMove) return;
      }
    }
    expect(r.current.game.won, isTrue);
  }
}

void main() {
  testWidgets('Заставка, пять аквариумов, 250 ракушек и продолжение', (
    t,
  ) async {
    final s = Session(t);
    await s.mount(home: true);
    await s.icon('Правила');
    await s.icon('Закрыть правила');
    await s.icon('Играть');
    final original = s.r.current;
    s.play(firstMove: true);
    await s.icon('На главную');
    expect(s.r.log.running, isFalse);
    await s.icon('Уровни');
    await s.tap(find.bySemanticsLabel('Песчаная бухта. Уровни 1–50'));
    expect(find.bySemanticsLabel('Уровень 1. Начат'), findsOneWidget);
    await s.tap(find.bySemanticsLabel('Назад'));
    await s.tap(find.bySemanticsLabel('Назад'));
    await s.icon('Продолжить');
    expect(s.r.current, original);
    expect(s.r.current.game.bridgeCount, 1);
    expect(s.r.log.running, isTrue);
    for (var b = 0; b < 5; b++) {
      final n = b * 50 + 1;
      final title = themeFor(s.r.log.source, n - 1).title;
      await s.icon('На главную');
      await s.icon('Уровни');
      expect(find.text('Скоро'), findsNothing);
      await s.tap(find.bySemanticsLabel('$title. Уровни $n–${n + 49}'));
      for (var j = n; j < n + 50; j++) {
        expect(
          find.bySemanticsLabel('Уровень $j. ${j == 1 ? "Начат" : "Не начат"}'),
          findsOneWidget,
        );
      }
      await s.tap(find.bySemanticsLabel('Уровень ${n + 49}. Не начат'));
      expect(s.r.index, n + 48);
      expect(s.r.log.running, isTrue);
      await s.icon('На главную');
      await s.mount(restart: true, home: true);
      expect(find.text('Уровень ${n + 49}'), findsOneWidget);
      await s.icon('Продолжить');
      expect(s.r.index, n + 48);
    }
    s.play();
    await s.icon('На главную');
    await s.icon('Уровни');
    await s.tap(find.bySemanticsLabel('Янтарный лес. Уровни 201–250'));
    await s.tap(find.bySemanticsLabel('Уровень 250. Пройден'));
    expect(s.r.current.game.won, isTrue);
    expect(s.r.current.number, 1);
  });
  testWidgets('Пять бухт, все номера и границы, пропуск и возврат', (t) async {
    final s = Session(t);
    await s.mount();
    for (var b = 0; b < 5; b++) {
      await s.open(b * 50 + 49);
      await s.icon('Мои результаты');
      final numbers = t
          .widgetList<Text>(
            find.descendant(
              of: find.byType(Results),
              matching: find.byType(Text),
            ),
          )
          .map((w) => w.data ?? '')
          .where((v) => RegExp(r'^\d+( [✓·↷])?$').hasMatch(v))
          .map((v) => int.parse(v.split(' ').first))
          .toList();
      expect(numbers, List.generate(50, (j) => b * 50 + j + 1));
      await s.press('К задаче');
      final a = s.r.current;
      s.play(firstMove: true);
      await s.press('Пропуск');
      if (b < 4) {
        expect(s.r.index, (b + 1) * 50);
        expect(a.skipped, isTrue);
        await s.mount(restart: true);
        await s.open(b * 50 + 49);
      } else {
        expect(find.text('Мои результаты'), findsOneWidget);
        await s.press('К задаче');
      }
      expect(s.r.current.skipped, isFalse);
      expect(s.r.current.game.bridgeCount, 1);
      expect(s.r.current.number, 1);
      expect(s.r.log.deferred, 0);
    }
    await s.open(0);
    await s.open(122);
    await s.open(201);
  });
  testWidgets('Первая победа, просмотр, возврат и вторая попытка', (t) async {
    final s = Session(t);
    await s.mount();
    final id = questionCodes.keys.firstWhere(
      (id) => questionCodes[id] != 'repair-1' && seriesById[id]!.position != 50,
    );
    final i = seriesById[id]!.number - 1;
    await s.open(i);
    s.play();
    await s.mount(restart: true);
    await s.press('Дальше');
    await s.tap(
      find.descendant(of: find.byType(Sheet), matching: find.text('4')),
    );
    await s.tap(find.text('Дальше').hitTestable());
    await s.tap(find.byKey(ValueKey('answer-${questionCodes[id]}-0')));
    await s.tap(find.text('Дальше').hitTestable());
    expect(s.r.index, i + 1);
    await s.open(i);
    final first = s.r.current;
    expect(first.score, 4);
    expect(first.responses.values.single, 0);
    await s.press('Дальше');
    expect(s.r.index, i + 1);
    await s.open(i);
    await s.icon('Играть снова');
    await s.press('Отмена');
    expect(s.r.current, first);
    await s.icon('Играть снова');
    await s.press('Играть снова');
    expect(s.r.current.number, 2);
    expect(s.r.current.game.bridgeCount, 0);
    expect(s.r.current.responses, isEmpty);
    s.play();
    await s.mount(restart: true);
    await s.press('Дальше');
    await s.press('Пропустить');
    expect(s.r.index, i + 1);
    expect(s.r.log.events.where((e) => e['kind'] == 'ask').length, 1);
    expect(s.r.log.solved, 1);
    await s.icon('Мои результаты');
    await s.press('Попытки и файл');
    final count = s.r.log.events.length;
    await s.tap(
      find.descendant(
        of: find.byKey(ValueKey(first.id)),
        matching: find.text('Повтор'),
      ),
    );
    await s.press('Вперёд');
    await s.press('Назад');
    await s.press('К самой долгой паузе');
    await s.press('Закрыть');
    expect(s.r.log.events.length, count);
    await s.press('К задаче');
    expect(s.r.index, i + 1);
    final old = s.r.log.attempts.singleWhere((a) => a.id == first.id);
    expect(old.score, 4);
    expect(old.responses.values.single, 0);
    expect(old.frames.length, first.frames.length);
  });
  testWidgets('Дальше после победы на границе и итоги последней задачи', (
    t,
  ) async {
    final s = Session(t);
    await s.mount();
    for (var n = 50; n <= 250; n += 50) {
      await s.open(n - 1);
      s.play();
      await s.mount(restart: true);
      final before = s.r.current;
      await s.press(n == 250 ? 'Итоги' : 'Дальше');
      await s.press('Пропустить');
      if (before.asked) {
        await s.tap(find.text('Дальше').hitTestable());
        expect(before.questionsSkipped, isTrue);
      }
      if (n < 250) {
        expect(s.r.index, n);
        expect(s.r.log.running, isTrue);
      } else {
        expect(find.text('Мои результаты'), findsOneWidget);
        await s.press('К задаче');
        expect(s.r.index, 249);
        expect(s.r.current.game.won, isTrue);
      }
      expect(s.r.log.solved, n ~/ 50);
    }
  });
}
