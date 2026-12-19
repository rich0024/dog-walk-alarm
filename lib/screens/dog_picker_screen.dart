import 'package:material_ui/material_ui.dart';

import '../game/accessories.dart';
import '../game/breeds.dart';
import '../services/stage_records.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';

/// Name the dog and pick which dog goes on the walks. Every dog plays
/// the same.
class DogPickerScreen extends StatefulWidget {
  const DogPickerScreen({super.key});

  @override
  State<DogPickerScreen> createState() => _DogPickerScreenState();
}

class _DogPickerScreenState extends State<DogPickerScreen> {
  late final _name = TextEditingController(text: Breed.dogName.value);
  int _stars = 0;

  @override
  void initState() {
    super.initState();
    const StageRecords().totalStars().then((n) {
      if (mounted) setState(() => _stars = n);
    });
  }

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
            _Wear(stars: _stars),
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

/// What the dog wears. Each thing unlocks with stars from the stages.
class _Wear extends StatelessWidget {
  const _Wear({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Accessory>(
      valueListenable: Accessory.current,
      builder: (context, worn, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What ${Breed.called()} wears',
              style: nunito(15, 700, color: Palette.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in Accessory.values)
                ChoiceChip(
                  avatar: a.unlockedWith(stars)
                      ? null
                      : const Icon(Icons.star_rounded,
                          size: 18, color: Palette.orange),
                  label: Text(
                      a.unlockedWith(stars) ? a.label : '${a.label} (${a.stars})'),
                  selected: worn == a,
                  onSelected: a.unlockedWith(stars)
                      ? (_) => Accessory.choose(a)
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'You have $stars ${stars == 1 ? 'star' : 'stars'}. Earn more on the Walks stages.',
            style: nunito(14, 600, color: Palette.muted),
          ),
        ],
      ),
    );
  }
}
