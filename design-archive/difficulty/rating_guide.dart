import 'package:material_ui/material_ui.dart';

// Keep the descriptions in sync with the five rows in ratings.md.
const _scale = [
  (
    'Сразу всё ясно',
    'Уже при первом взгляде понятна почти вся цепочка. Остаётся провести '
        'линии. Хороший пример — очевидная задача без двойных связей. '
        'Наличие одной очевидной двойной само по себе не повышает балл.',
  ),
  (
    'Легко по шагам',
    'Всего решения сразу не видно. Достаточно посмотреть на ближайших '
        'соседей, посчитать свободные щупальца и провести одну или две '
        'линии. Каждый ход легко открывает следующий.',
  ),
  (
    'Спокойно, несложно',
    'Иногда останавливаюсь, пересчитываю, перевожу взгляд в другую часть '
        'поля. Почти всегда знаю, где продолжать. Могу решать так долго '
        'без напряжения.',
  ),
  (
    'Нужно сосредоточиться',
    'Хотя бы раз приходится собрать несколько условий вместе, охватить '
        'большую часть поля или ненадолго проверить последствия хода. '
        'После этого снова понятно, как идти дальше. Вполне комфортно.',
  ),
  (
    'Пришлось поломать голову',
    'Очевидные ходы кончились. Несколько раз мысленно проигрываю «если '
        'здесь соединю, что останется там?» или долго ищу выход из одного '
        'тупика. Могу решить без единой отмены и всё равно поставить 5.',
  ),
];

class RatingGuideButton extends StatelessWidget {
  const RatingGuideButton({super.key, this.onVisibility});

  final ValueChanged<bool>? onVisibility;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () async {
      onVisibility?.call(true);
      try {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 16,
            ),
            backgroundColor: const Color(0xfff7fffb),
            title: const Text('Шкала сложности'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, (title, description)) in _scale.indexed) ...[
                    if (i > 0) const Divider(height: 24),
                    Text(
                      '${i + 1} · $title',
                      style: const TextStyle(
                        color: Color(0xff14695f),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(description),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('К оценке'),
              ),
            ],
          ),
        );
      } finally {
        onVisibility?.call(false);
      }
    },
    child: const Text('Как выбрать оценку?'),
  );
}
