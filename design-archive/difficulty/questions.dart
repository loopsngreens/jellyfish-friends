// Approved wording and policy. No assignments or analysis in this file.
import 'study/history.dart' show answers, question;

const questionVersion = 'questions-01';
const maxQuestions = 3;

// One invitation per attempt, after the optional review. The order of
// eligible topics is fixed before play. Never fill unused slots by default.
List<String> questionsFor({
  required bool first,
  required Iterable<String> planned,
  required bool separate,
  required bool reset,
  required bool won,
  required bool reviewed,
  required bool asked,
}) {
  if (!won || !reviewed || asked) return const [];
  final eligible = <String>{};
  if (first) {
    for (final id in planned) {
      if (!prompts.containsKey(id) || id == 'reset-1') {
        throw ArgumentError('Invalid planned topic');
      }
      if (id != 'repair-1' || separate) eligible.add(id);
    }
  }
  if (reset) eligible.add('reset-1');
  return List<String>.unmodifiable(eligible.take(maxQuestions));
}

typedef Prompt = ({String text, List<String> options});
const prompts = <String, Prompt>{
  'whole-1': (
    text: 'Как ты представляла себе поле, пока решала задачу?',
    options: [
      'Мысленно делила на участки',
      'Держала в голове всё поле',
      'Чередовала оба подхода',
      'Не обращала внимания',
    ],
  ),
  'click-1': (
    text: 'Был момент, когда ты вдруг увидела сразу несколько ходов?',
    options: [
      'Да, в начале',
      'Да, в середине',
      'Да, ближе к концу',
      'Нет, решала постепенно',
      'Не помню',
    ],
  ),
  'joy-1': (
    text: 'Какой момент в решении порадовал больше всего?',
    options: [
      'Когда нашла один важный ход',
      'Когда увидела сразу несколько ходов',
      'Когда закончила',
      'Другой момент',
      'Ничего не выделялось',
    ],
  ),
  'ahead-1': (
    text: 'Часто ли ты мысленно проверяла, что будет после хода?',
    options: ['Ни разу', 'Один раз', 'Несколько раз', 'Не помню'],
  ),
  'start-1': (
    text: 'Как ты выбрала первый ход?',
    options: [
      'Сразу увидела, что делать',
      'Сначала сравнила варианты',
      'Решила попробовать наугад',
      'Иначе',
      'Не помню',
    ],
  ),
  'phase-1': (
    text: 'В какой момент пришлось больше всего думать?',
    options: [
      'В начале',
      'В середине',
      'Ближе к концу',
      'Всё шло примерно одинаково',
      'Не помню',
    ],
  ),
  'delay-1': (
    text: 'Что больше всего задержало?',
    options: [
      'Ничего',
      'Поиск места на поле',
      'Подсчёт связей',
      'Проверка последствий',
      'Управление',
      'Другое',
    ],
  ),
  'trace-1': (
    text: 'Легко было заметить, какие медузы стоят на одной линии?',
    options: [
      'Да, сразу',
      'Иногда приходилось приглядываться',
      'Часто теряла линию взглядом',
      'Не помню',
    ],
  ),
  'read-1': (
    text: 'Как читались числа на общем виде поля?',
    options: [
      'Сразу различала все',
      'К некоторым приглядывалась',
      'Было трудно разобрать многие',
      'Почти не смотрела на общий вид',
      'Не помню',
    ],
  ),
  'strands-1': (
    text: 'Легко было различать одинарные и двойные связи?',
    options: [
      'Да, сразу',
      'Приходилось приглядываться',
      'Иногда путала',
      'Не помню',
    ],
  ),
  'length-1': (
    text: 'Как тебе длина этой партии?',
    options: [
      'Хотелось подольше',
      'В самый раз',
      'Затянулась',
      'Трудно сказать',
    ],
  ),
  'finish-1': (
    text: 'Что ты чувствовала ближе к концу задачи?',
    options: [
      'До конца было интересно',
      'Приятно было спокойно закончить',
      'Хотелось уже закончить',
      'Другое',
      'Не помню',
    ],
  ),
  'repair-1': (
    text: 'Что ты чувствовала, когда пришлось менять связи после того, как все числа сошлись?',
    options: [
      'Интересно было разобраться',
      'Спокойно поправила',
      'Было досадно',
      'По-разному',
      'Не помню',
    ],
  ),
  'reset-1': (text: question, options: answers),
};
