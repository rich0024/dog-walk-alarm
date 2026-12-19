import 'package:material_ui/material_ui.dart';

import '../game/breeds.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';

/// Pick which dog goes on the walks. Every dog plays the same.
class DogPickerScreen extends StatelessWidget {
  const DogPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.navy,
      appBar: AppBar(
        backgroundColor: Palette.navy,
        foregroundColor: Palette.cream,
        title: Text('Your dog', style: nunito(26, 800)),
      ),
      body: ValueListenableBuilder<Breed>(
        valueListenable: Breed.current,
        builder: (context, chosen, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            for (final b in Breed.values) ...[
              _DogCard(
                breed: b,
                chosen: b == chosen,
                onTap: () => Breed.choose(b),
              ),
              const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _DogCard extends StatelessWidget {
  const _DogCard(
      {required this.breed, required this.chosen, required this.onTap});

  final Breed breed;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: chosen,
      label: breed.label,
      child: Material(
        color: Palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: chosen ? Palette.orange : const Color(0x33F1E8D8),
            width: chosen ? 3 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
            child: Row(
              children: [
                DogSprite(chosen ? 'walk' : 'win', height: 120, breed: breed),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(breed.label, style: nunito(21, 800)),
                      const SizedBox(height: 4),
                      Text(breed.blurb,
                          style: nunito(15, 600, color: Palette.muted)),
                    ],
                  ),
                ),
                if (chosen)
                  Image.asset('assets/images/ui/icons/icon_check.png',
                      width: 28, color: Palette.orange),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
