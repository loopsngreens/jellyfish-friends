import 'package:material_ui/material_ui.dart';

import 'brush_icon.dart';

class LagoonButton extends StatelessWidget {
  const LagoonButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.mark,
    this.glass = false,
    this.compact = false,
  });

  static const _ink = Color(0xff193f41);

  final VoidCallback? onPressed;
  final String label;
  final String? mark;
  final bool glass;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final mark = this.mark;
    final enabled = onPressed != null;
    final disabledInk = _ink.withValues(alpha: .72);
    final iconColor = enabled ? _ink : disabledInk;
    return Align(
      widthFactor: compact ? 1 : null,
      child: SizedBox(
        width: compact ? 178 : (glass ? 330 : 260),
        child: DecoratedBox(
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
            onPressed: onPressed,
            style: TextButton.styleFrom(
              foregroundColor: _ink,
              disabledForegroundColor: disabledInk,
              minimumSize: Size.fromHeight(compact ? 48 : (glass ? 65 : 54)),
              padding: compact
                  ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                  : const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: compact ? 15 : (glass ? 20 : 16),
                fontWeight: FontWeight.w900,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!glass && mark != null) ...[
                  BrushIcon(mark, size: 22, color: iconColor),
                  const SizedBox(width: 7),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
                if (glass && mark != null) ...[
                  const SizedBox(width: 7),
                  BrushIcon(mark, size: 23, color: iconColor),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
