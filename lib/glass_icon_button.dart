import 'package:material_ui/material_ui.dart';

import 'button_feedback.dart';

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.size = 48,
    this.primary = false,
  });

  static const artwork = AssetImage('assets/controls/icon-glass.webp');

  final String label;
  final Widget icon;
  final VoidCallback? onPressed;
  final double size;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final outline = Theme.of(context).colorScheme.primary;
    return SizedBox.square(
      dimension: size,
      child: ButtonFeedback(
        builder: (states) => DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: artwork,
              fit: BoxFit.contain,
              opacity: enabled ? 1 : .48,
              colorFilter: primary
                  ? const ColorFilter.mode(
                      Color(0xffc7ffdd),
                      BlendMode.modulate,
                    )
                  : null,
            ),
          ),
          child: IconButton(
            statesController: states,
            onPressed: onPressed,
            style:
                IconButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(size * .22),
                  ),
                ).copyWith(
                  overlayColor: IconButtonTheme.of(context).style?.overlayColor,
                  side: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.focused)
                        ? BorderSide(color: outline, width: 2)
                        : null,
                  ),
                ),
            icon: Semantics(
              label: label,
              child: Opacity(opacity: enabled ? 1 : .58, child: icon),
            ),
          ),
        ),
      ),
    );
  }
}
