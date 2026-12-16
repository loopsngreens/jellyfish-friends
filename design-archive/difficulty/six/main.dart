import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' show min;

import 'package:material_ui/material_ui.dart';
import 'package:jellyfish_friends/game_icon.dart';
import 'package:jellyfish_friends/main.dart' show JellyfishFriends;
import 'package:jellyfish_friends/ocean_board.dart';
import 'package:jellyfish_friends/puzzle.dart';

import '../boards.dart' show parseBoard;

@JS('sixLoad')
external JSPromise<JSString> loadSource();
@JS('sixSave')
external JSPromise<JSNumber> saveLog(JSString data);

const solo = bool.fromEnvironment('SOLO_PROBE');
const sandy = bool.fromEnvironment('SANDY_PROBE');
const dozen = sandy || bool.fromEnvironment('DOZEN_PROBE');
const fieldCount = sandy
    ? 50
    : solo
    ? 1
    : dozen
    ? 12
    : 6;
void main() => runApp(const JellyfishFriends(home: SixFields()));

class SixFields extends StatefulWidget {
  const SixFields({super.key});
  @override
  State<SixFields> createState() => _SixState();
}

const ink = Color(0xff163e46),
    teal = Color(0xff11665d),
    cream = Color(0xfffffdf4);
const background = AssetImage(
  'assets/design/pack-backgrounds/sandy-cove-02.webp',
);

class _SixState extends State<SixFields> with WidgetsBindingObserver {
  final watch = Stopwatch();
  final history = <List>[];
  late List<String> grids;
  late Game game;
  Game? preview;
  int cursor = 0;
  List<List> moves = [];
  int index = 0, offset = 0, acked = 0;
  int? selected, answer;
  bool running = false,
      loaded = false,
      confirm = false,
      started = false,
      failed = false,
      unavailable = false;
  int get elapsed => offset + watch.elapsedMilliseconds;
  bool get finished => index == fieldCount;
  bool get playing => loaded && !finished && running && !game.won && !confirm;
  bool get pending => acked < history.length;
  Game fresh() => Game(parseBoard(grids[index], index + 1));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    watch.stop();
    super.dispose();
  }

  Future<void> init() async {
    try {
      final data = jsonDecode((await loadSource().toDart).toDart);
      grids = (data['grids'] as List).cast<String>();
      if (grids.length != fieldCount) throw const FormatException();
      game = fresh();
      for (final e in data['events']) {
        if (e[0] != index + 1 || e[1] < offset) throw const FormatException();
        started = true;
        offset = e[1];
        history.add(e);
        switch (e[2]) {
          case 'connect':
            if (game.connect(e[3], e[4]) != BridgeResult.allowed)
              throw const FormatException();
          case 'remove':
            game.remove(bridgeBetween(e[3], e[4]));
          case 'undo':
            game.undo();
          case 'reset':
            game.reset();
          case 'answer':
            answer = e[3];
          case 'next':
            if (!game.won) throw const FormatException();
            advance();
        }
      }
      acked = data['acked'];
      if (!mounted) return;
      setState(() {
        loaded = true;
        running = !finished && game.won;
      });
      if (pending) unawaited(persist());
    } catch (_) {
      if (mounted) setState(() => unavailable = true);
    }
  }

  void advance() {
    preview = null;
    moves = [];
    index++;
    offset = 0;
    watch.stop();
    watch.reset();
    answer = null;
    selected = null;
    started = false;
    if (!finished) game = fresh();
  }

  Future<void> persist() async {
    final sent = history.length;
    try {
      final n = (await saveLog(jsonEncode(history).toJS).toDart).toDartInt;
      if (mounted && n >= acked)
        setState(() {
          acked = n;
          failed = false;
        });
    } catch (_) {
      if (mounted && acked < sent) setState(() => failed = true);
    }
  }

  void log(String kind, [List args = const []]) {
    history.add([index + 1, elapsed, kind, ...args]);
    unawaited(persist());
  }

  void start() {
    setState(() {
      running = true;
      watch.start();
      log(started ? 'resume' : 'start');
      started = true;
    });
  }

  void pause(String kind) {
    if (!playing) return;
    setState(() {
      watch.stop();
      running = false;
      selected = null;
      log(kind);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) pause('background');
  }

  void tap(int i) {
    if (!playing) return;
    setState(() {
      final a = selected;
      if (a != null && a != i) {
        if (game.connect(a, i) == BridgeResult.allowed) {
          selected = null;
          if (game.won) watch.stop();
          history.add([index + 1, elapsed, 'connect', a, i]);
          if (game.won) history.add([index + 1, elapsed, 'win']);
          unawaited(persist());
          return;
        }
        log('reject', [a, i]);
      }
      if (a == i) {
        selected = null;
        log('clear');
      } else if (game.freeTentacles(i) > 0) {
        selected = i;
        log('select', [i]);
      }
    });
  }

  void remove(Bridge e) {
    if (!playing || !game.bridges.containsKey(e)) return;
    setState(() {
      selected = null;
      game.remove(e);
      log('remove', [e.from, e.to]);
    });
  }

  void undo() {
    if (!playing || !game.canUndo) return;
    setState(() {
      selected = null;
      game.undo();
      log('undo');
    });
  }

  void askReset() {
    setState(() {
      watch.stop();
      selected = null;
      confirm = true;
      log('askReset');
    });
  }

  void reset(bool yes) {
    setState(() {
      confirm = false;
      if (yes) game.reset();
      log(yes ? 'reset' : 'cancel');
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        watch.start();
      } else {
        running = false;
      }
    });
  }

  void next() {
    if (finished || !game.won || preview != null) return;
    setState(() {
      history.add([index + 1, elapsed, 'next', answer]);
      advance();
      running = false;
      if (!finished) {
        running = true;
        started = true;
        watch.start();
        log('start');
      } else {
        unawaited(persist());
      }
    });
  }

  // The winning Game remains intact, so the clock and event log stay closed.
  void seek(int change) {
    if (!game.won || finished) return;
    if (preview == null) {
      moves = history
          .where(
            (e) =>
                e[0] == index + 1 &&
                const {'connect', 'remove', 'undo', 'reset'}.contains(e[2]),
          )
          .toList();
      cursor = moves.length;
    }
    final target = (cursor + change).clamp(0, moves.length);
    final copy = fresh();
    for (final e in moves.take(target)) {
      switch (e[2]) {
        case 'connect':
          copy.connect(e[3], e[4]);
        case 'remove':
          copy.remove(bridgeBetween(e[3], e[4]));
        case 'undo':
          copy.undo();
        case 'reset':
          copy.reset();
      }
    }
    setState(() {
      cursor = target;
      preview = cursor == moves.length ? null : copy;
    });
  }

  Widget playback() => pill(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Ход $cursor из ${moves.length} · Время остановлено',
            style: const TextStyle(color: teal, fontWeight: FontWeight.w700),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: cursor == 0 ? null : () => seek(-1),
                child: const Text('Отменить'),
              ),
              TextButton(
                onPressed: () => seek(1),
                child: const Text('Вернуть'),
              ),
            ],
          ),
          action('К результату', () => setState(() => preview = null)),
        ],
      ),
    ),
  );

  Widget pill(Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: cream.withValues(alpha: .96),
      borderRadius: BorderRadius.circular(26),
      boxShadow: const [
        BoxShadow(
          color: Color(0x18143c43),
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
  Widget title(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(
      color: ink,
      fontSize: 25,
      fontWeight: FontWeight.w900,
    ),
  );
  Widget action(String text, VoidCallback go) => FilledButton(
    onPressed: go,
    style: FilledButton.styleFrom(
      backgroundColor: teal,
      foregroundColor: Colors.white,
      minimumSize: const Size(150, 48),
    ),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
    ),
  );
  Widget panel(List<Widget> children) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 366),
          child: pill(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const JellyMark(size: 82, free: 0),
                  const SizedBox(height: 8),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Widget description(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 16,
        height: 1.35,
        color: ink,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
  Widget problem() => pill(
    TextButton(
      onPressed: () => unawaited(persist()),
      child: const Text(
        'Нет записи на диск · Повторить',
        style: TextStyle(color: Color(0xff983f24)),
      ),
    ),
  );
  Widget label() => pill(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            solo
                ? (game.won ? 'Поле пройдено' : 'Маленькая бухта')
                : game.won
                ? 'Поле ${index + 1} пройдено'
                : 'Поле ${index + 1} из $fieldCount',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: ink,
            ),
          ),
          const SizedBox(width: 14),
          for (
            int i = sandy ? index ~/ 10 * 10 : 0;
            i < (sandy ? index ~/ 10 * 10 + 10 : fieldCount);
            i++
          )
            Container(
              width: dozen ? 6 : 11,
              height: dozen ? 6 : 11,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < index || (i == index && game.won)
                    ? teal
                    : i == index
                    ? const Color(0xffdf944d)
                    : const Color(0xffd2e3dd),
              ),
            ),
        ],
      ),
    ),
  );
  Widget review() => sandy
      ? pill(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: [
                TextButton(
                  onPressed: () => seek(-1),
                  child: const Text('Просмотр'),
                ),
                action(index == fieldCount - 1 ? 'Завершить' : 'Дальше', next),
              ],
            ),
          ),
        )
      : pill(
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Сколько раз пришлось остановиться и подумать?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 7,
                  children: [
                    for (int k = 0; k < 4; k++)
                      ChoiceChip(
                        label: Text(['0', '1', '2', '3+'][k]),
                        showCheckmark: false,
                        selected: answer == k,
                        selectedColor: teal,
                        labelStyle: TextStyle(
                          color: answer == k ? Colors.white : ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                        onSelected: (v) => setState(() {
                          answer = v ? k : null;
                          log('answer', [answer]);
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    if (dozen)
                      TextButton(
                        onPressed: () => seek(-1),
                        child: const Text(
                          'Отменить',
                          style: TextStyle(
                            color: teal,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    action(
                      index == fieldCount - 1 ? 'Завершить' : 'Дальше',
                      next,
                    ),
                  ],
                ),
                const Text(
                  'Можно без ответа · Время остановлено',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: teal),
                ),
              ],
            ),
          ),
        );
  Widget content() {
    if (unavailable)
      return panel([
        title('Не удалось открыть запись'),
        description(
          'История не заменена. Проверь локальный сервер и обнови страницу.',
        ),
      ]);
    if (!loaded) return const Center(child: CircularProgressIndicator());
    if (finished)
      return panel([
        title(
          solo
              ? 'Поле решено!'
              : dozen
              ? (sandy ? 'Бухта пройдена!' : 'Все 12 полей решены!')
              : 'Все шесть решены!',
        ),
        description(
          pending
              ? 'Сохраняем результаты…'
              : 'Результаты сохранены на компьютере. Можно вернуться в чат.',
        ),
        if (failed) problem(),
      ]);
    if (confirm)
      return panel([
        title('Начать поле заново?'),
        description('Линии на этом поле будут сняты. История ходов останется.'),
        action('Продолжить', () => reset(false)),
        TextButton(
          onPressed: () => reset(true),
          child: const Text('Начать заново'),
        ),
      ]);
    if (!running)
      return panel([
        title(
          started
              ? 'Поле ${index + 1} · Пауза'
              : index == 0
              ? (solo
                    ? 'Маленькая бухта'
                    : dozen
                    ? (sandy ? 'Песчаная бухта' : 'Двенадцать полей')
                    : 'Шесть полей')
              : 'Поле ${index + 1} из $fieldCount',
        ),
        description(
          started
              ? 'Позиция сохранена. Время на паузе не учитывается.'
              : sandy
              ? '50 новых полей. Собери всех медуз в одну компанию. Ходы и время сохраняются на этом компьютере.'
              : 'Соедини всех медуз в одну компанию. Ходы и время между ними сохраняются на этом компьютере.',
        ),
        action(started ? 'Продолжить' : 'Начать', start),
        if (failed) problem(),
      ]);
    return LayoutBuilder(
      builder: (context, box) {
        final width = min(box.maxWidth, min(580.0, box.maxHeight * .83));
        return Center(
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                label(),
                Expanded(
                  child: IgnorePointer(
                    ignoring: game.won,
                    child: OceanBoard(
                      key: ObjectKey(preview ?? game),
                      game: preview ?? game,
                      backdrop: OceanBackdrop.sunnyCove,
                      framed: false,
                      selected: selected,
                      onJellyfish: tap,
                      onBridge: remove,
                      onBackground: () {
                        if (playing && selected != null)
                          setState(() {
                            selected = null;
                            log('clear');
                          });
                      },
                    ),
                  ),
                ),
                if (failed) problem(),
                if (preview != null)
                  playback()
                else if (game.won)
                  review()
                else
                  pill(
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Отменить ход',
                            onPressed: game.canUndo ? undo : null,
                            icon: Opacity(
                              opacity: game.canUndo ? 1 : .35,
                              child: const GameIcon(GameSymbol.undo, size: 34),
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip: 'Пауза',
                            onPressed: () => pause('pause'),
                            icon: const GameIcon(GameSymbol.pause, size: 34),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip: 'Начать заново',
                            onPressed: game.bridges.isEmpty ? null : askReset,
                            icon: Opacity(
                              opacity: game.bridges.isEmpty ? 0.35 : 1,
                              child: const GameIcon(
                                GameSymbol.restart,
                                size: 34,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xffd8f3ee),
        image: DecorationImage(
          image: sandy
              ? AssetImage(
                  'assets/design/pack-backgrounds/sandy-cove-0${[2, 3, 1, 4, 5][index % 5]}.webp',
                )
              : background,
          fit: BoxFit.cover,
        ),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(6, 12, 6, 12),
        child: SizedBox.expand(child: content()),
      ),
    ),
  );
}
