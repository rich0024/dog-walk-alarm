import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The rounded orange (primary) or outlined dark (secondary) button from the
/// mockups.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = true,
    this.height = 64,
  });

  final String label;
  final String? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: primary ? Palette.orange : const Color(0xCC24232A),
        shape: StadiumBorder(
          side: primary
              ? BorderSide.none
              : const BorderSide(color: Palette.cream, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: height,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Image.asset(
                    'assets/images/ui/icons/$icon.png',
                    width: height * 0.4,
                    height: height * 0.4,
                    color: Palette.cream,
                  ),
                  const SizedBox(width: 10),
                ],
                Text(label, style: nunito(height * 0.34, 800)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
