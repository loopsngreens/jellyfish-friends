import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jellyfish_friends/game_icon.dart';
import 'package:jellyfish_friends/glass_icon_button.dart';
import 'package:jellyfish_friends/ocean_board.dart';
import 'package:jellyfish_friends/puzzle.dart';
import 'package:jellyfish_friends/rules_sheet.dart';

import 'package:jellyfish_friends/level_picker.dart' show pickStudyField;
import 'package:jellyfish_friends/levels.dart' show LevelProgress, LevelPack;
import 'package:jellyfish_friends/start_screen.dart';

import 'dialogs.dart';
import 'history.dart';
import 'recorder.dart';
import 'zoom.dart';
import 'themes.dart';

class StudyScreen extends StatefulWidget {
  const StudyScreen({
    super.key,
    required this.recorder,
    this.startAtHome = false,
  });
  final bool startAtHome;
  final Recorder recorder;
  @override
  State<StudyScreen> createState() => _StudyState();
}

class _StudyState extends State<StudyScreen> with WidgetsBindingObserver {
  Recorder get rec => widget.recorder;
  Attempt get a => rec.current;
  Game get game => a.game;
  late bool home = widget.startAtHome;

  void showHome() {
    rec.overlay('pause', true);
    setState(() {
      selected = null;
      home = true;
    });
  }

  void play() {
    rec.overlay('pause', false);
    setState(() => home = false);
  }

  Widget start() {
    final index = rec.index;
    final bay =
        rec.log.source.metadata(rec.log.source.keys[index])['bay'] as String;
    final resume = rec.log.events.any((e) => e['kind'] == 'layout')
        ? 'Уровень ${index + 1}'
        : null;
    final pack = index ~/ 50;
    if (pack < LevelPack.values.length) {
      return StartScreen(
        pack: LevelPack.values[pack],
        resumeTitle: resume,
        onPlay: play,
        onChooseField: chooseBay,
        onRules: rules,
      );
    }
    return StartScreen.additionalBay(
      bay: bay,
      resumeTitle: resume,
      onPlay: play,
      onChooseField: chooseBay,
      onRules: rules,
    );
  }

  int? selected;
  Object? layout;
  bool get zoomable => rec.log.source.canZoom(rec.index) && !game.won;
  late final view = BoardView((action, percent) {
    if (!mounted || !zoomable || !rec.log.running) return;
    rec.record('view', [action, percent]);
    if (rec.failedAt != null) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    rec.storageListeners.add(storageChanged);
    WidgetsBinding.instance.addObserver(this);
    syncVisibility();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    rec.storageListeners.remove(storageChanged);
    view.dispose();
    super.dispose();
  }

  void storageChanged() {
    if (mounted) setState(() {});
  }

  void syncVisibility() {
    final state = WidgetsBinding.instance.lifecycleState;
    rec.overlay('hidden', state != null && state != AppLifecycleState.resumed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted) setState(syncVisibility);
  }

  void change(String event, [List args = const []]) {
    setState(() {
      selected = null;
      rec.record(event, args);
      if (rec.log.source.zoomFrom != null &&
          (game.won ||
              event == 'open' ||
              event == 'again' ||
              event == 'reset')) {
        view.reset();
      }
    });
  }

  void tap(int i) {
    final from = selected;
    if (!rec.log.running || (zoomable && !view.allowTap)) return;
    if (from != null && from != i) {
      if (game.canConnect(from, i) == BridgeResult.allowed) {
        change('connect', [from, i]);
        return;
      }
      rec.record('reject', [from, i]);
    }
    setState(() {
      if (from == i) {
        selected = null;
      } else if (game.freeTentacles(i) > 0) {
        selected = i;
      }
    });
  }

  void go(int index) {
    layout = null;
    change('open', [rec.boardArg(index)]);
  }

  Future<void> review({bool advance = false}) async {
    final saved = await feedbackForm(context, rec, advance: advance);
    if (!mounted) return;
    if (saved != null && (advance || saved) && game.won && !a.asked) {
      if (a.multi) {
        if (rec.log.pendingQuestions.isNotEmpty) await askBatch(context, rec);
      } else if (rec.log.source.hasReview && a.resetSeq != null) {
        await ask(context, rec);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> next() async {
    if (game.won) {
      if (!a.reviewed && !a.asked) await review(advance: true);
      if (a.multi && !a.reviewed) return;
    } else {
      change('skip');
    }
    if (!mounted) return;
    if (rec.index == rec.log.source.keys.length - 1) {
      await results();
    } else {
      go(rec.index + 1);
    }
  }

  Future<void> rules() async {
    rec.overlay('rules', true);
    try {
      await showRulesSheet(context);
    } finally {
      rec.overlay('rules', false);
    }
    if (mounted) setState(() {});
  }

  Future<void> pause() async {
    rec.overlay('pause', true);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Sheet(
        'Пауза',
        [Text('Задача ${rec.index + 1}', textAlign: TextAlign.center)],
        [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Продолжить'),
          ),
        ],
      ),
    );
    rec.overlay('pause', false);
    if (mounted) setState(() {});
  }

  Future<void> again() async {
    rec.overlay('pause', true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Sheet(
        'Ещё раз?',
        [const Text('Предыдущая партия и отзыв останутся в результатах.')],
        [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Играть снова'),
          ),
        ],
      ),
    );
    rec.overlay('pause', false);
    if (ok == true && mounted) {
      layout = null;
      change('again', [rec.boardArg(rec.index)]);
    }
  }

  Future<void> chooseBay() async {
    final log = rec.log;
    final solved = {
      for (final a in log.attempts)
        if (a.game.won) a.board,
    };
    final progress = List.generate(log.source.keys.length, (i) {
      if (solved.contains(i)) return LevelProgress.open;
      final attempt = log.latest(i);
      return attempt != null && (attempt.frames.length > 1 || attempt.skipped)
          ? LevelProgress.ajar
          : LevelProgress.closed;
    });
    rec.overlay('results', true);
    int? selectedIndex;
    try {
      selectedIndex = await pickStudyField(context, progress);
    } finally {
      rec.overlay('results', false);
    }
    if (!mounted) return;
    if (selectedIndex == null) return;
    if (selectedIndex != rec.index) go(selectedIndex);
    if (home) play();
  }

  Future<void> results() async {
    rec.overlay('results', true);
    final log = rec.log;
    final index = await showDialog<int>(
      context: context,
      builder: (_) => Results(rec),
    );
    if (!mounted) return;
    if (log == rec.log) {
      rec.overlay('results', false);
    } else {
      layout = null;
      selected = null;
      if (rec.log.source.zoomFrom != null) view.reset();
      syncVisibility();
    }
    if (index != null || (a.multi && a.skipped)) {
      go(index ?? rec.index);
    } else {
      setState(() {});
    }
  }

  Widget icon(GameSymbol symbol, String label, VoidCallback? action) =>
      GlassIconButton(
        label: label,
        icon: GameIcon(symbol),
        onPressed: action,
        size: 44,
      );

  Widget field(BuildContext context, BoxConstraints constraints) {
    final size = MediaQuery.sizeOf(context);
    final mobile =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    final rotated = mobile && size.width > size.height;
    final box = constraints.biggest;
    final key = (a, box, size, rotated);
    if (layout != key) {
      layout = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || layout != key) return;
        rec.record('layout', [
          rotated,
          {
            'width': size.width,
            'height': size.height,
            ...OceanBoard.measurements(box, game.puzzle),
          },
        ]);
        if (rec.failedAt != null) setState(() {});
      });
    }
    final board = OceanBoard(
      key: ObjectKey(game),
      game: game,
      backdrop: themeFor(rec.log.source, rec.index).backdrop,
      framed: false,
      selected: selected,
      onJellyfish: tap,
      onBridge: (e) {
        if (zoomable && !view.allowTap) return;
        if (rec.log.running) change('remove', [e.from, e.to]);
      },
      onBackground: () {
        if (!zoomable || view.allowTap) setState(() => selected = null);
      },
    );
    return IgnorePointer(
      ignoring: game.won,
      child: zoomable ? view.viewport(box, board) : board,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (home) return start();
    final theme = themeFor(rec.log.source, rec.index);
    final won = game.won;
    final label = a.score == null ? 'Оценить' : 'Оценка ${a.score}';
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xffd8f3ee),
          image: DecorationImage(
            image: AssetImage(theme.background),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(6, 10, 6, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.startAtHome)
                        icon(GameSymbol.home, 'На главную', showHome),
                      icon(GameSymbol.levels, 'Мои результаты', results),
                      Flexible(
                        child: FilledButton.tonal(
                          onPressed: theme.title.isEmpty ? results : chooseBay,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  theme.title.isEmpty
                                      ? 'Задача ${rec.index + 1} из ${rec.log.source.keys.length}'
                                      : '${theme.title}\nЗадача ${rec.index + 1} из ${rec.log.source.keys.length}',
                                  textAlign: TextAlign.center,
                                  style: labelStyle,
                                ),
                                if (theme.title.isNotEmpty)
                                  const Icon(
                                    Icons.keyboard_arrow_down,
                                    semanticLabel: 'Выбрать бухту',
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (zoomable)
                        ListenableBuilder(
                          listenable: view,
                          builder: (_, _) => !view.enlarged
                              ? const SizedBox.shrink()
                              : SizedBox(
                                  height: 44,
                                  width: 76,
                                  child: FilledButton.tonal(
                                    onPressed: () {
                                      if (rec.log.running) view.fit();
                                    },
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      backgroundColor: mint,
                                    ),
                                    child: Semantics(
                                      label: 'Всё поле',
                                      excludeSemantics: true,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.zoom_out_map,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${view.percent}%',
                                              style: labelStyle,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      icon(GameSymbol.pause, 'Пауза', pause),
                      icon(GameSymbol.rules, 'Правила', rules),
                    ],
                  ),
                  Expanded(child: LayoutBuilder(builder: field)),
                  if (rec.failedAt != null || won || a.separated)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: mint,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: rec.failedAt != null
                          ? TextButton(
                              onPressed: results,
                              child: Text(
                                'Нет записи с события № ${rec.failedAt}. Выгрузить или повторить',
                                textAlign: TextAlign.center,
                              ),
                            )
                          : Text(
                              won
                                  ? 'Все медузы вместе!'
                                  : 'Соедини все группы в одну компанию.',
                              textAlign: TextAlign.center,
                              style: labelStyle,
                            ),
                    ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: mint,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        if (!won)
                          icon(
                            GameSymbol.undo,
                            'Отменить ход',
                            game.canUndo ? () => change('undo') : null,
                          ),
                        if (!won)
                          icon(
                            GameSymbol.restart,
                            'Сбросить поле',
                            game.bridges.isEmpty ? null : () => change('reset'),
                          )
                        else
                          icon(GameSymbol.restart, 'Играть снова', again),
                        Flexible(
                          flex: 6,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onPressed: () => review(),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label, style: labelStyle),
                            ),
                          ),
                        ),
                        Flexible(
                          flex: 5,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed: next,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                won
                                    ? (rec.index ==
                                              rec.log.source.keys.length - 1
                                          ? 'Итоги'
                                          : 'Дальше')
                                    : 'Пропуск',
                                style: labelStyle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Results extends StatefulWidget {
  const Results(this.rec, {super.key});
  final Recorder rec;
  @override
  State<Results> createState() => _ResultsState();
}

enum _Panel { boards, bays, attempts }

class _ResultsState extends State<Results> {
  late int start = rec.index ~/ 50 * 50;
  late _Panel panel = rec.failedAt == null ? _Panel.boards : _Panel.attempts;
  void show(_Panel next) => setState(() => panel = next);

  @override
  void initState() {
    super.initState();
    rec.storageListeners.add(storageChanged);
  }

  @override
  void dispose() {
    rec.storageListeners.remove(storageChanged);
    super.dispose();
  }

  void storageChanged() {
    if (!mounted) return;
    setState(() {
      if (rec.failedAt != null) {
        panel = _Panel.attempts;
        message = null;
      } else {
        message = 'Запись восстановлена.';
      }
    });
  }

  Recorder get rec => widget.rec;
  String? message;
  bool busy = false;
  void download() {
    try {
      rec.export();
      message = 'Сохрани JSON в «Файлы». В нём есть твои ответы.';
    } catch (_) {
      message = 'Не удалось начать выгрузку. Попробуй ещё раз.';
    }
    setState(() {});
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final file = await rec.port.pick();
      if (file == null || !mounted) return;
      final other = History.decode(file, file: true, source: rec.log.source);
      if (!rec.log.canReplaceWith(other)) {
        message = 'Эта копия уже загружена.';
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => Sheet(
          'Заменить историю?',
          [
            Text(
              'В файле решено ${other.solved} из ${rec.log.source.keys.length}. Попыток — ${other.attempts.length}. Откроется задача ${other.index + 1}.',
            ),
            const SizedBox(height: 10),
            const Text(
              'Текущие партии и отзывы этой пробы будут заменены. Чтобы их оставить, сначала выгрузи свою копию.',
            ),
          ],
          [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Заменить'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await rec.restore(other);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      message = 'Не удалось восстановить копию. Проверь версию, целостность файла и доступ к хранилищу. История не заменена.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final log = rec.log;
    final exported = rec.lastExport;
    final total = log.source.keys.length;
    final large = total > 50;
    final solved = {
      for (final a in log.attempts)
        if (a.game.won) a.board,
    };
    final boards = !large || panel == _Panel.boards;
    final attempts = !large || panel == _Panel.attempts;
    return Sheet(
      'Мои результаты',
      scrollKey: ValueKey((panel, start)),
      [
        Text(
          'Решено ${log.solved} из ${rec.log.source.keys.length}   ·   Отложено ${log.deferred}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        if (large && panel == _Panel.bays)
          for (var bay = 0; bay < total; bay += 50)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: option(
                '${themeFor(log.source, bay).title} · ${bay + 1}–${bay + 50}',
                start == bay,
                () {
                  start = bay;
                  show(_Panel.boards);
                },
              ),
            ),
        if (boards) ...[
          if (log.source.keys.length > 50)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                themeFor(log.source, start).title,
                style: labelStyle,
                textAlign: TextAlign.center,
              ),
            ),
          Wrap(
            alignment: WrapAlignment.center,
            runSpacing: 4,
            spacing: 4,
            children: [
              for (final (i, _) in log.source.keys.indexed.skip(start).take(50))
                option(
                  '${i + 1}${solved.contains(i)
                      ? " ✓"
                      : large && log.latest(i)?.skipped == true
                      ? " ↷"
                      : log.latest(i) != null
                      ? " ·"
                      : ""}',
                  rec.index == i,
                  () => Navigator.pop(context, i),
                  width: 54,
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        if (boards)
          const Text(
            'Нажми номер, чтобы открыть задачу',
            textAlign: TextAlign.center,
          ),
        if (boards && large)
          const Text(
            '· начата   ↷ отложена   ✓ решена',
            textAlign: TextAlign.center,
          ),
        if (attempts) ...[
          const Divider(height: 22),
          if (rec.failedAt != null) ...[
            Text(
              rec.conflict
                  ? 'История изменилась в другой вкладке. Выгрузи эту копию до перезагрузки. Запись из другой вкладки сохранена.'
                  : 'События с № ${rec.failedAt} есть только в памяти. Сохрани файл до закрытия вкладки.',
              style: labelStyle,
            ),
            TextButton(
              onPressed: () => setState(rec.retryWrite),
              child: const Text('Повторить запись'),
            ),
          ],
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                message!,
                textAlign: TextAlign.center,
                style: labelStyle,
              ),
            ),
          FilledButton(
            onPressed: busy ? null : download,
            child: const Text('Выгрузить JSON'),
          ),
          Text(
            exported == null
                ? 'Выгрузок ещё не было'
                : 'Запрос выгрузки · ${DateTime.parse(exported).toLocal().toString().substring(0, 16)}',
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: busy ? null : load,
            child: const Text('Открыть копию'),
          ),
          const Divider(height: 16),
          for (final a in log.attempts.reversed)
            Row(
              key: ValueKey(a.id),
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '№ ${a.board + 1} · попытка ${a.number}',
                          style: labelStyle,
                        ),
                        if (log.source.hasReview) Text(a.dimensions),
                        Text(
                          '${a.game.won
                              ? "Решена"
                              : a.skipped
                              ? "Отложена"
                              : "Начата"} · ${duration(a.active)}',
                        ),
                        Text(
                          'Оценка ${a.score ?? "—"}${a.interest == null ? "" : " · ${interests[a.interest!]}"}',
                        ),
                      ],
                    ),
                  ),
                ),
                if (a.frames.length > 1)
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => Replay(
                          a,
                          backdrop: themeFor(log.source, a.board).backdrop,
                        ),
                      ),
                    ),
                    child: const Text('Повтор'),
                  ),
              ],
            ),
        ],
      ],
      [
        if (large) ...[
          TextButton(
            onPressed: busy
                ? null
                : () =>
                      show(panel == _Panel.bays ? _Panel.boards : _Panel.bays),
            child: Text(panel == _Panel.bays ? 'Номера' : 'Бухты'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => show(
                    panel == _Panel.attempts ? _Panel.boards : _Panel.attempts,
                  ),
            child: Text(panel == _Panel.attempts ? 'Номера' : 'Попытки и файл'),
          ),
        ],
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('К задаче'),
        ),
      ],
    );
  }
}
