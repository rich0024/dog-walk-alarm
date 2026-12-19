import 'package:material_ui/material_ui.dart';

import '../game/accessories.dart';
import '../game/breeds.dart';
import '../game/stages.dart';
import '../game/wardrobe.dart';
import '../services/stage_records.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';
import '../widgets/pill_button.dart';
import '../widgets/stars.dart';
import 'shop_screen.dart';
import 'format.dart';
import 'walk_screen.dart';

/// Pick a place to walk. Leads to that place's three stages.
class WalksScreen extends StatefulWidget {
  const WalksScreen({super.key});

  @override
  State<WalksScreen> createState() => _WalksScreenState();
}

class _WalksScreenState extends State<WalksScreen> {
  Map<String, double> _best = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await const StageRecords().all();
    if (mounted) setState(() => _best = b);
  }

  int _stars(Scene s) {
    var n = 0;
    for (final st in Stage.of(s)) {
      final t = _best[st.id];
      if (t != null) n += st.starsFor(t);
    }
    return n;
  }

  Future<void> _open(Scene s) async {
    if (!Wardrobe.canWalk(s)) return _locked(s);
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => StagesScreen(scene: s)));
    _load();
  }

  /// Says what the scene needs, and offers the shop.
  Future<void> _locked(Scene s) async {
    final item = s.needs!;
    final shop = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Palette.navy,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DogSprite('walk', height: 130, scene: s, wear: Accessory.none),
            Text('${s.label} is snowy!',
                textAlign: TextAlign.center, style: nunito(24, 800)),
            const SizedBox(height: 6),
            Text(
              '${Breed.called(capital: true)} needs the ${item.label} to '
              'stay warm here. Trade ${item.price} stars for it in the '
              'star shop.',
              textAlign: TextAlign.center,
              style: nunito(16, 600, color: Palette.muted),
            ),
            const SizedBox(height: 16),
            PillButton(
              label: 'Go to the star shop',
              icon: 'icon_paw',
              height: 54,
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (shop != true || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ShopScreen(focus: item)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.navy,
      appBar: AppBar(
        backgroundColor: Palette.navy,
        foregroundColor: Palette.cream,
        title: Text('Walks', style: nunito(26, 800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          for (final s in Scene.values) ...[
            _SceneCard(
              scene: s,
              stars: _stars(s),
              onTap: s.ready ? () => _open(s) : null,
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({required this.scene, required this.stars, this.onTap});

  final Scene scene;
  final int stars;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Palette.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0x33F1E8D8)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Opacity(
                opacity: scene.ready ? 1 : 0.55,
                child: Image.asset(
                  scene.thumbnail,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x0024232A), Color(0xE624232A)],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(scene.label, style: nunito(22, 800))),
                    if (scene.ready && !Wardrobe.canWalk(scene)) ...[
                      const Icon(Icons.lock_rounded,
                          color: Palette.cream, size: 20),
                      const SizedBox(width: 4),
                      Text('Needs ${scene.needs!.label}',
                          style: nunito(15, 700)),
                    ] else if (scene.ready)
                      Text('$stars / 9', style: nunito(16, 800))
                    else
                      Text(
                        'Coming soon',
                        style: nunito(15, 700, color: Palette.muted),
                      ),
                    if (scene.ready && Wardrobe.canWalk(scene))
                      const Icon(
                        Icons.star_rounded,
                        color: Palette.orange,
                        size: 22,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The three stages of one place, with best times and stars.
class StagesScreen extends StatefulWidget {
  const StagesScreen({super.key, required this.scene});

  final Scene scene;

  @override
  State<StagesScreen> createState() => _StagesScreenState();
}

class _StagesScreenState extends State<StagesScreen> {
  Map<String, double> _best = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await const StageRecords().all();
    if (mounted) setState(() => _best = b);
  }

  Future<void> _play(Stage s) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WalkScreen(stage: s, practice: true),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.navy,
      appBar: AppBar(
        backgroundColor: Palette.navy,
        foregroundColor: Palette.cream,
        title: Text(widget.scene.label, style: nunito(24, 800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset(
              widget.scene.thumbnail,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          for (final s in Stage.of(widget.scene)) ...[
            _StageRow(stage: s, best: _best[s.id], onTap: () => _play(s)),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.stage,
    required this.best,
    required this.onTap,
  });

  final Stage stage;
  final double? best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = best;
    return Material(
      color: Palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0x33F1E8D8)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Palette.orange,
                  shape: BoxShape.circle,
                ),
                child: Text('${stage.number}', style: nunito(22, 800)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${stage.kind.label}  ·  ${stage.metres.toInt()} m',
                      style: nunito(19, 800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      b == null
                          ? stage.kind.blurb
                          : 'Best ${walkTime(b)}  ·  '
                                '3 stars under ${walkTime(stage.tightTime)}',
                      style: nunito(14, 600, color: Palette.muted),
                    ),
                  ],
                ),
              ),
              Stars(count: b == null ? 0 : stage.starsFor(b)),
            ],
          ),
        ),
      ),
    );
  }
}
