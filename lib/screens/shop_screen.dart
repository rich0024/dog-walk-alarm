import 'package:material_ui/material_ui.dart';

import '../game/accessories.dart';
import '../game/breeds.dart';
import '../game/stages.dart';
import '../game/wardrobe.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';
import '../widgets/pill_button.dart';

/// Trade stars for things the dog wears. Tapping an item tries it on the
/// dog at the top, with everything else it has on, so you can see it
/// before you buy, and every trade asks first.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, this.focus});

  /// The item to show first, e.g. the winter outfit from Christmas Town.
  final Item? focus;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late Item _item = widget.focus ??
      Item.values.firstWhere((i) => i.fits(Breed.current.value));

  Future<void> _trade() async {
    final item = _item;
    final left = Wardrobe.stars.value - item.price;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.navy,
        title: Text('Trade ${item.price} stars?', style: nunito(22, 800)),
        content: Text(
          'You get the ${item.label}, and you\'ll have $left '
          '${left == 1 ? 'star' : 'stars'} left.',
          style: nunito(16, 600, color: Palette.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Not now', style: nunito(16, 700)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.orange),
            onPressed: () => Navigator.pop(context, true),
            child: Text('Trade', style: nunito(16, 800, color: Palette.navy)),
          ),
        ],
      ),
    );
    if (ok != true || !await Wardrobe.buy(item)) return;
    await Wearing.putOn(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(item == Item.snowBoots
          ? 'Christmas Town is open! ${Breed.called(capital: true)} '
              'puts the boots on in the snow.'
          : '${Breed.called(capital: true)} is wearing the ${item.label}!'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.navy,
      appBar: AppBar(
        backgroundColor: Palette.navy,
        foregroundColor: Palette.cream,
        title: Text('Star shop', style: nunito(26, 800)),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: Wardrobe.stars,
            builder: (context, n, _) => Padding(
              padding: const EdgeInsets.only(right: 18),
              child: Row(children: [
                const Icon(Icons.star_rounded,
                    color: Palette.orange, size: 26),
                const SizedBox(width: 4),
                Text('$n', style: nunito(22, 800)),
              ]),
            ),
          ),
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
      body: AnimatedBuilder(
        animation: Listenable.merge(
            [Wardrobe.stars, Wardrobe.owned, Wearing.current]),
        // The preview stays put while the items scroll under it.
        builder: (context, _) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(children: [
              _Preview(item: _item),
              const SizedBox(height: 12),
              _Action(item: _item, onTrade: _trade),
            ]),
          ),
          Expanded(
            child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            for (final slot in Slot.values) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 0, 8),
                child: Text(slot.label,
                    style: nunito(16, 800, color: Palette.muted)),
              ),
              for (final i in Item.values.where(
                  (i) => i.slot == slot && i.fits(Breed.current.value))) ...[
                _ItemCard(
                  item: i,
                  selected: i == _item,
                  onTap: () => setState(() => _item = i),
                ),
                const SizedBox(height: 12),
              ],
            ],
            const SizedBox(height: 4),
            Text(
              'Stages pay stars when you beat your best. Alarm walks pay '
              'their stars every morning, up to ${Wardrobe.alarmDailyMax} a day.',
              textAlign: TextAlign.center,
              style: nunito(14, 600, color: Palette.muted),
            ),
          ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// The dog trotting along in the item being looked at.
class _Preview extends StatelessWidget {
  const _Preview({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 210,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Palette.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0x33F1E8D8)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          DogSprite(
            'walk',
            height: 150,
            wear: {...Wearing.current.value, item.slot: item},
            scene: Scene.pineLake,
          ),
          Text('Trying on: ${item.label}',
              style: nunito(15, 700, color: Palette.muted)),
        ],
      ),
    );
  }
}

/// Trade, wear, or how many more stars it takes.
class _Action extends StatelessWidget {
  const _Action({required this.item, required this.onTrade});

  final Item item;
  final VoidCallback onTrade;

  @override
  Widget build(BuildContext context) {
    if (!Wardrobe.owns(item)) {
      final short = item.price - Wardrobe.stars.value;
      return Column(children: [
        PillButton(
          label: 'Trade ${item.price} stars',
          icon: 'icon_paw',
          height: 56,
          onPressed: short > 0 ? null : onTrade,
        ),
        if (short > 0) ...[
          const SizedBox(height: 6),
          Text(
            'You need $short more ${short == 1 ? 'star' : 'stars'}. '
            'Finish walks to earn them.',
            style: nunito(14, 600, color: Palette.muted),
          ),
        ],
      ]);
    }
    final wearing = Wearing.wears(item);
    return PillButton(
      label: wearing ? 'Take it off' : 'Wear it',
      icon: 'icon_check',
      primary: !wearing,
      height: 56,
      onPressed: () =>
          wearing ? Wearing.takeOff(item) : Wearing.putOn(item),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard(
      {required this.item, required this.selected, required this.onTap});

  final Item item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final owned = Wardrobe.owns(item);
    final wearing = Wearing.wears(item);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: Material(
        color: Palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: selected ? Palette.orange : const Color(0x33F1E8D8),
            width: selected ? 3 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
            child: Row(
              children: [
                DogSprite(
                  'win',
                  height: 84,
                  wear: {item.slot: item},
                  scene: Scene.pineLake,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.label, style: nunito(19, 800)),
                      Text(item.blurb,
                          style: nunito(14, 600, color: Palette.muted)),
                    ],
                  ),
                ),
                if (wearing)
                  Text('Wearing', style: nunito(15, 800, color: Palette.orange))
                else if (owned)
                  Text('Yours', style: nunito(15, 800, color: Palette.muted))
                else ...[
                  const Icon(Icons.star_rounded,
                      color: Palette.orange, size: 22),
                  Text('${item.price}', style: nunito(18, 800)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
