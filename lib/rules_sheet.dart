import 'package:material_ui/material_ui.dart';

import 'brush_icon.dart';
import 'button_feedback.dart';
import 'lagoon_button.dart';

const _reference = [
  (
    'Что значит число на жемчужине?',
    'Столько новых друзей хочет завести медуза. '
        'Каждая дружеская связь занимает по одному щупальцу у обеих медуз.',
  ),
  (
    'Кого можно соединить?',
    'Нажми на медузу со свободным щупальцем. Пузырьки покажут доступных соседок. '
        'Связи идут до ближайшей медузы по горизонтали или вертикали, '
        'без пересечений. Между двумя соседними медузами можно наладить до двух связей.',
  ),
  (
    'Как поправить ход?',
    'Нажми на связь, чтобы убрать одну линию. Ракушка со стрелкой отменяет последний ход.',
  ),
  (
    'Когда победа?',
    'У всех медуз заняты щупальца. От любой медузы можно добраться по связям до любой другой.',
  ),
];

Future<bool?> showRulesSheet(
  BuildContext context, {
  bool offerTutorial = false,
}) => showDialog<bool>(
  context: context,
  builder: (context) {
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 408),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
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
                        'Правила игры',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  ButtonFeedback(
                    builder: (states) => IconButton(
                      statesController: states,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Semantics(
                        label: 'Закрыть правила',
                        child: const BrushIcon('close'),
                      ),
                    ),
                  ),
                ],
              ),
              for (final (question, answer) in _reference) ...[
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  child: Text(
                    question,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(answer, style: theme.textTheme.bodyMedium),
              ],
              if (offerTutorial) ...[
                const SizedBox(height: 16),
                LagoonButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  label: 'Пройти обучение',
                  glass: true,
                  compact: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  },
);
