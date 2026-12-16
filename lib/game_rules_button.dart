import 'package:material_ui/material_ui.dart';

import 'game_icon.dart';
import 'glass_icon_button.dart';
import 'rules_sheet.dart';

class GameRulesButton extends StatelessWidget {
  const GameRulesButton({super.key, this.onPressed});
  final VoidCallback? onPressed;

  static const size = 57.0;
  static const boardClearance = 50.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 620),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 14),
      child: GlassIconButton(
        size: size,
        label: 'Правила',
        icon: const GameIcon(GameSymbol.rules, size: 27),
        onPressed: onPressed ?? () => showRulesSheet(context),
      ),
    );
  }
}
