import 'package:material_ui/material_ui.dart';

/// Colours and type from assets/ui/components/ui_spec.json.
abstract final class Palette {
  static const cream = Color(0xFFF1E8D8);
  static const orange = Color(0xFFD9824F);
  static const navy = Color(0xFF24232A);
  static const taupe = Color(0xFF4F4743);
  static const card = Color(0xE62A2830);
  static const muted = Color(0xB3F1E8D8);
}

/// Nunito is a variable font, so weight is set through its axis.
TextStyle nunito(double size, double weight, {Color color = Palette.cream}) =>
    TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      color: color,
      fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
      fontVariations: [FontVariation.weight(weight)],
      height: 1.15,
    );

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.orange,
      brightness: Brightness.dark,
      primary: Palette.orange,
      surface: Palette.navy,
      onSurface: Palette.cream,
    ),
    scaffoldBackgroundColor: Palette.navy,
  );
  return base.copyWith(
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.cream : Palette.cream,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? Palette.orange : Palette.taupe,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}
