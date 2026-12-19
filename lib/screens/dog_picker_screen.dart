import 'package:material_ui/material_ui.dart';

import '../game/accessories.dart';
import '../game/breeds.dart';
import '../game/wardrobe.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';
import 'shop_screen.dart';

/// Name the dog and pick which dog goes on the walks. Every dog plays
/// the same.
class DogPickerScreen extends StatefulWidget {
  const DogPickerScreen({super.key});

  @override
  State<DogPickerScreen> createState() => _DogPickerScreenState();
}

class _DogPickerScreenState extends State<DogPickerScreen> {
  late final _name = TextEditingController(text: Breed.dogName.value);
  @override
  void dispose() {
    Breed.rename(_name.text);
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.navy,
      appBar: AppBar(
        backgroundColor: Palette.navy,
        foregroundColor: Palette.cream,
        title: Text('Your dog', style: nunito(26, 800)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Palette.orange),
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Done', style: nunito(16, 800, color: Palette.navy)),
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder<Breed>(
        valueListenable: Breed.current,
        builder: (context, chosen, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            TextField(
              controller: _name,
              maxLength: 20,
              textCapitalization: TextCapitalization.words,
              style: nunito(20, 700),
              decoration: InputDecoration(
                labelText: 'Name',
                hintText: 'What do you call your dog?',
                filled: true,
                fillColor: Palette.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onChanged: Breed.rename,
            ),
            const SizedBox(height: 4),
            const _Wear(),
            const SizedBox(height: 18),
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

/// What the dog wears: the things bought in the star shop, and the way
/// to the shop.
class _Wear extends StatelessWidget {
  const _Wear();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(
          [Wearing.current, Wardrobe.owned, Wardrobe.stars]),
      builder: (context, _) {
        final worn = Wearing.current.value.values.toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('What ${Breed.called()} wears',
                style: nunito(15, 700, color: Palette.muted)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in worn)
                  InputChip(
                    label: Text(i.label),
                    onDeleted: () => Wearing.takeOff(i),
                  ),
                if (worn.isEmpty)
                  const Chip(label: Text('Nothing yet')),
                ActionChip(
                  avatar: const Icon(Icons.star_rounded,
                      size: 18, color: Palette.orange),
                  label: Text('Star shop (${Wardrobe.stars.value})'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const ShopScreen()),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
