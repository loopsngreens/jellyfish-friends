import 'package:material_ui/material_ui.dart';

import 'brush_icon.dart';
import 'button_feedback.dart';
import 'rules_sheet.dart';

class GameRulesButton extends StatelessWidget {
  const GameRulesButton({super.key});

  static const size = 57.0;
  static const boardClearance = 50.0;
  static const _bookSize = 27.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 620),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 14),
      child: SizedBox.square(
        dimension: size,
        child: ButtonFeedback(
          builder: (states) => IconButton(
            statesController: states,
            onPressed: () => showRulesSheet(context),
            style: IconButton.styleFrom(
              padding: EdgeInsets.zero,
              shape: const OvalBorder(),
            ),
            icon: Semantics(
              label: 'Правила',
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.asset(
                    'assets/controls/abalone-rules.png',
                    width: size,
                    height: size,
                    excludeFromSemantics: true,
                  ),
                  Transform.translate(
                    offset: const Offset(.7, 1),
                    child: const BrushIcon(
                      'rules',
                      size: _bookSize,
                      color: Color(0xffefd4b2),
                    ),
                  ),
                  const BrushIcon(
                    'rules',
                    size: _bookSize,
                    color: Color(0xff4e2919),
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
