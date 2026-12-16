import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:jellyfish_friends/ocean_board.dart';

import '../rating_guide.dart';
import '../questions.dart' show prompts;
import 'history.dart';
import 'recorder.dart';

const sea = Color(0xff176c65);
const mint = Color(0xfff6fff9);
const titleStyle = TextStyle(fontSize: 21, fontWeight: FontWeight.w800);
const labelStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w800);

class Sheet extends StatelessWidget {
  const Sheet(this.title, this.body, this.buttons, {super.key, this.scrollKey});
  final Key? scrollKey;
  final String title;
  final List<Widget> body, buttons;
  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: mint,
    insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: titleStyle, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                key: scrollKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: buttons,
            ),
          ],
        ),
      ),
    ),
  );
}

Widget option(String text, bool chosen, VoidCallback tap, {double? width}) =>
    Semantics(
      selected: chosen,
      child: SizedBox(
        width: width,
        height: 46,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            side: BorderSide(color: chosen ? sea : const Color(0xffb3d6ca)),
            backgroundColor: chosen ? sea : Colors.white,
            foregroundColor: chosen ? Colors.white : sea,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
          onPressed: tap,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: labelStyle),
          ),
        ),
      ),
    );

Future<bool?> feedbackForm(
  BuildContext context,
  Recorder rec, {
  required bool advance,
}) async {
  final a = rec.current;
  var score = a.score, interest = a.interest;
  var note = a.note;
  rec.overlay('form', true);
  try {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => Sheet(
          'Задача ${a.board + 1} · Отзыв',
          [
            if (rec.log.source.hasReview)
              Text(
                a.dimensions,
                textAlign: TextAlign.center,
                style: labelStyle,
              ),
            const Text('Все ответы по желанию', textAlign: TextAlign.center),
            const SizedBox(height: 14),
            const Text(
              'Насколько сложно?',
              style: labelStyle,
              textAlign: TextAlign.center,
            ),
            RatingGuideButton(onVisibility: (on) => rec.overlay('guide', on)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var n = 1; n <= 5; n++)
                  option(
                    '$n',
                    score == n,
                    () => refresh(() => score = score == n ? null : n),
                    width: 43,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Хочется ещё одну такую?',
              style: labelStyle,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (i, label) in interests.indexed)
                  Expanded(
                    flex: i == 0 ? 5 : 3,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: option(
                        label,
                        interest == i,
                        () =>
                            refresh(() => interest = interest == i ? null : i),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: a.note,
              onChanged: (v) => note = v,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Заметка',
                hintText: 'Пара слов, если хочется',
                border: OutlineInputBorder(),
              ),
            ),
            if (rec.log.source.hasReview && a.asked)
              TextButton(
                onPressed: () => a.multi ? askBatch(ctx, rec) : ask(ctx, rec),
                child: Text(
                  a.multi ? 'Изменить ответы' : 'Изменить ответ о сбросе',
                ),
              ),
          ],
          [
            TextButton(
              onPressed: () {
                if (rec.log.source.hasReview && advance)
                  rec.record('skipReview');
                Navigator.pop(ctx, false);
              },
              child: Text(advance ? 'Пропустить' : 'Отмена'),
            ),
            FilledButton(
              onPressed: () {
                rec.record('feedback', [score, interest, note]);
                Navigator.pop(ctx, true);
              },
              child: Text(advance ? 'Дальше' : 'Сохранить'),
            ),
          ],
        ),
      ),
    );
  } finally {
    rec.overlay('form', false);
  }
}

Future<void> askBatch(BuildContext context, Recorder rec) async {
  final a = rec.current;
  final editing = a.asked;
  rec.overlay('question', true);
  try {
    if (!editing) rec.record('ask');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          final values = a.responses;
          return Sheet(
            'По желанию',
            [
              const Text(
                'Повторное нажатие снимет ответ',
                textAlign: TextAlign.center,
              ),
              for (final (n, code) in values.keys.indexed) ...[
                if (n > 0)
                  const Divider(height: 28)
                else
                  const SizedBox(height: 16),
                Text(
                  prompts[code]!.text,
                  style: labelStyle,
                  textAlign: TextAlign.center,
                ),
                for (final (i, label) in prompts[code]!.options.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Semantics(
                      selected: values[code] == i,
                      child: OutlinedButton(
                        key: ValueKey('answer-$code-$i'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          backgroundColor: values[code] == i
                              ? sea
                              : Colors.white,
                          foregroundColor: values[code] == i
                              ? Colors.white
                              : sea,
                          side: BorderSide(
                            color: values[code] == i
                                ? sea
                                : const Color(0xffb3d6ca),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: () => refresh(() {
                          rec.record('answer', [
                            code,
                            a.responses[code] == i ? null : i,
                          ]);
                        }),
                        child: Text(
                          label,
                          style: labelStyle,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
            [
              FilledButton(
                onPressed: () {
                  if (!ModalRoute.of(ctx)!.isCurrent) return;
                  if (!editing && a.responses.values.every((v) => v == null))
                    rec.record('skipQuestions');
                  Navigator.pop(ctx);
                },
                child: Text(editing ? 'Готово' : 'Дальше'),
              ),
            ],
          );
        },
      ),
    );
  } finally {
    rec.overlay('question', false);
  }
}

Future<void> ask(BuildContext context, Recorder rec) async {
  final a = rec.current;
  rec.overlay('question', true);
  if (!a.asked) rec.record('ask');
  try {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => Sheet(
          question,
          [
            const Text('Можно пропустить', textAlign: TextAlign.center),
            for (final (i, label) in answers.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: option(
                  label,
                  a.answer == i,
                  () => refresh(() {
                    rec.record('answer', [a.answer == i ? null : i]);
                  }),
                ),
              ),
          ],
          [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Дальше'),
            ),
          ],
        ),
      ),
    );
  } finally {
    rec.overlay('question', false);
  }
}

String duration(int ms) {
  final seconds = ms ~/ 1000;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

class Replay extends StatefulWidget {
  const Replay(
    this.attempt, {
    super.key,
    this.backdrop = OceanBackdrop.sunnyCove,
  });
  final OceanBackdrop backdrop;
  final Attempt attempt;
  @override
  State<Replay> createState() => _ReplayState();
}

class _ReplayState extends State<Replay> {
  Timer? timer;
  int step = 0;
  Attempt get a => widget.attempt;
  int get end => a.frames.length - 1;

  void seek(int value, {bool automatic = false}) {
    if (!automatic || value == end) {
      timer?.cancel();
      timer = null;
    }
    setState(() => step = value);
  }

  void play() {
    if (timer != null) {
      seek(step);
      return;
    }
    if (step == end) step = 0;
    setState(
      () => timer = Timer.periodic(
        const Duration(milliseconds: 950),
        (_) => seek(step + 1, automatic: true),
      ),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const labels = {
      'start': 'До первого хода',
      'connect': 'Линия добавлена',
      'remove': 'Линия снята',
      'reset': 'Сброс',
      'undo': 'Отмена',
    };
    final frame = a.frames[step];
    return Scaffold(
      backgroundColor: const Color(0xffcef2ee),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Повтор · № ${a.board + 1} · попытка ${a.number}',
                        style: labelStyle,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Закрыть'),
                    ),
                  ],
                ),
                Expanded(
                  child: IgnorePointer(
                    child: OceanBoard(
                      key: ValueKey(step),
                      game: a.replay(step),
                      backdrop: widget.backdrop,
                      framed: false,
                      selected: null,
                      onJellyfish: (_) {},
                      onBridge: (_) {},
                      onBackground: () {},
                    ),
                  ),
                ),
                Text(
                  '$step / $end  ·  ${labels[frame.kind]}  ·  ${duration(frame.at)}',
                  style: labelStyle,
                ),
                Text('До хода  ${(a.gap(step) / 1000).toStringAsFixed(1)} с'),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: step > 0 ? () => seek(step - 1) : null,
                      child: const Text('Назад'),
                    ),
                    FilledButton(
                      onPressed: play,
                      child: Text(timer != null ? 'Пауза' : 'Пуск'),
                    ),
                    TextButton(
                      onPressed: step < end ? () => seek(step + 1) : null,
                      child: const Text('Вперёд'),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => seek(a.longest),
                  child: const Text('К самой долгой паузе'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
