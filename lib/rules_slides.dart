import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum RulesAction { practice, skip }

Future<RulesAction?> showRulesSlides(BuildContext context) =>
    showDialog<RulesAction>(
      context: context,
      builder: (_) => const _RulesSlides(),
    );

typedef _Slide = ({String title, String? text, String art, String description});

const _slides = <_Slide>[
  (
    title: 'В океанских бухтах обитает много медуз, и каждая мечтает о друге.',
    text: null,
    art: 'bay-before.jpg',
    description: 'Начало «Тихой бухты». Девять медуз грустят. Поле без связей.',
  ),
  (
    title: 'Если правильно соединить все их щупальца, получится большая дружная компания!',
    text: null,
    art: 'bay-after.jpg',
    description: 'Та же «Тихая бухта» после победы. У всех девяти медуз заняты щупальца, и все улыбаются.',
  ),
  (
    title: 'Число на куполе',
    text: 'Число щупалец — это число будущих связей между медузой и её соседками.',
    art: 'tentacle-count.webp',
    description: 'Голубая единица связана с розовой тройкой справа. Голубая медуза довольна. У розовой ещё 2 свободных щупальца. Сиреневая двойка под ней совсем одинока.',
  ),
  (
    title: 'Найди соседку',
    text: 'Нажми на медузу, затем на ближайшую в том же ряду или столбце.',
    art: 'nearest-neighbor.webp',
    description: 'Выделена розовая тройка. От неё идут пунктиры к голубой единице слева и сиреневой двойке снизу.',
  ),
  (
    title: 'Дружба без преград',
    text: 'Щупальца не пересекают другие щупальца и не проходят сквозь других медуз.',
    art: 'clear-path.webp',
    description: 'Слева голубой пунктир пересекает готовую связь. Справа такой же пунктир проходит через розовую медузу. Оба хода помечены крестиками.',
  ),
  (
    title: 'До двух связей для пары',
    text: 'Между двумя медузами можно установить до двух связей.',
    art: 'two-connections.webp',
    description: 'Голубая единица соединена с розовой тройкой одной горизонтальной линией. Тройка соединена с сиреневой двойкой под ней двумя вертикальными линиями.',
  ),
  (
    title: 'Большая компания',
    text: 'Для победы займи все щупальца и соедини всех медуз в одну компанию.',
    art: 'one-company.webp',
    description: 'В обоих примерах щупальца всех пяти медуз заняты. Слева три медузы образуют одну группу, а две другие — вторую. Справа все пять соединены.',
  ),
];

class _RulesSlides extends StatefulWidget {
  const _RulesSlides();

  @override
  State<_RulesSlides> createState() => _RulesSlidesState();
}

class _RulesSlidesState extends State<_RulesSlides> {
  int _index = 0;

  bool get _lastSlide => _index == _slides.length - 1;

  void _previous() {
    if (_index > 0) setState(() => _index--);
  }

  void _next() {
    if (!_lastSlide) setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final slide = _slides[_index];
    return Dialog(
      backgroundColor: const Color(0xff102b40),
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): _previous,
          const SingleActivator(LogicalKeyboardKey.arrowRight): _next,
        },
        child: Focus(
          autofocus: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 418),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Как играть',
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Закрыть',
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 104),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                slide.title,
                                style: TextStyle(
                                  fontSize: slide.text == null ? 22 : 25,
                                  fontWeight: FontWeight.w900,
                                  height: 1.16,
                                ),
                              ),
                              if (slide.text case final text?) ...[
                                const SizedBox(height: 5),
                                Text(
                                  text,
                                  style: const TextStyle(
                                    color: Color(0xffbed6e3),
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                            ],
                          ),
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: AspectRatio(
                            aspectRatio: 1.23,
                            child: Image.asset(
                              'assets/rules/${slide.art}',
                              fit: BoxFit.contain,
                              semanticLabel: slide.description,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _index == 0 ? null : _previous,
                          child: const Text('Назад'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        child: Semantics(
                          label: 'Слайд ${_index + 1} из ${_slides.length}',
                          excludeSemantics: true,
                          child: Text('${_index + 1} / ${_slides.length}'),
                        ),
                      ),
                      Expanded(
                        child: FilledButton(
                          onPressed: _lastSlide
                              ? () => Navigator.of(context).pop()
                              : _next,
                          child: Text(_lastSlide ? 'Готово' : 'Дальше'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 3,
                    children: [
                      TextButton(
                        onPressed: () =>
                            Navigator.of(context).pop(RulesAction.skip),
                        child: const Text('Пропустить обучение'),
                      ),
                      TextButton(
                        onPressed: () =>
                            Navigator.of(context).pop(RulesAction.practice),
                        child: const Text('Пройти обучение'),
                      ),
                    ],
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
