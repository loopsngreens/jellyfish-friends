import 'package:material_ui/material_ui.dart';

import 'brush_icon.dart';
import 'rules_sheet.dart';

class GameRulesButton extends StatelessWidget {
  const GameRulesButton({super.key});

  static const size = 57.0;
  static const boardClearance = 50.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 620),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 14),
      child: SizedBox.square(
        dimension: size,
        child: IconButton(
          onPressed: () => showRulesSheet(context),
          tooltip: 'Правила',
          style: IconButton.styleFrom(
            padding: EdgeInsets.zero,
            shape: const OvalBorder(),
          ),
          icon: Stack(
            alignment: Alignment.center,
            children: [
              Image.asset(
                'assets/controls/abalone-rules.png',
                width: size,
                height: size,
                excludeFromSemantics: true,
              ),
              const BrushIcon('rules', size: 27),
            ],
          ),
        ),
      ),
    );
  }
}
