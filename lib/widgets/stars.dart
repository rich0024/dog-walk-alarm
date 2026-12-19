import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// One to three stars for a stage, with the missing ones dimmed.
class Stars extends StatelessWidget {
  const Stars({super.key, required this.count, this.size = 22});

  /// Stars earned, 0 to 3.
  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count of 3 stars',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              Icons.star_rounded,
              size: size,
              color: i < count ? Palette.orange : const Color(0x55F1E8D8),
            ),
        ],
      ),
    );
  }
}
