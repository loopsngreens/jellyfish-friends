import 'package:material_ui/material_ui.dart';

import 'button_feedback.dart';

class LagoonButton extends StatelessWidget {
  const LagoonButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.glass = false,
    this.compact = false,
  });

  static const _ink = Color(0xff193f41);

  final VoidCallback? onPressed;
  final String label;
  final bool glass;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final disabledInk = _ink.withValues(alpha: .72);
    return Align(
      widthFactor: compact ? 1 : null,
      child: SizedBox(
        width: compact ? 178 : (glass ? 330 : 260),
        child: ButtonFeedback(
          builder: (states) => DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(
                  glass
                      ? 'assets/controls/home-glass.webp'
                      : 'assets/controls/home-sand.webp',
                ),
                fit: BoxFit.fill,
                opacity: enabled ? 1 : .48,
              ),
            ),
            child: TextButton(
              statesController: states,
              onPressed: onPressed,
              style:
                  TextButton.styleFrom(
                    foregroundColor: _ink,
                    disabledForegroundColor: disabledInk,
                    minimumSize: Size.fromHeight(
                      compact ? 48 : (glass ? 65 : 54),
                    ),
                    padding: compact
                        ? const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          )
                        : const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: compact ? 15 : (glass ? 20 : 16),
                      fontWeight: FontWeight.w900,
                    ),
                  ).copyWith(
                    overlayColor: TextButtonTheme.of(context)
                        .style
                        ?.overlayColor,
                  ),
              child: Text(label, textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}
