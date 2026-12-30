import 'shop_ui.dart';
import 'package:flutter/material.dart';
import 'config.dart';
import 'play.dart';
import 'wallet.dart';
import 'sheet.dart';
import 'ui.dart';

class Shop extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Shop(this.w, this.p, {super.key});
  @override
  State<Shop> createState() => _ShopState();
}

class _ShopState extends State<Shop> {
  Category category = Category.skin;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.p.refresh();
    });
  }

  void topUp() {
    if (!widget.p.canBuy || widget.p.refreshing) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => PurchaseSheet(widget.w, widget.p),
    );
  }

  Future<void> choose(Item item) async {
    if (await widget.w.apply(item) || !mounted) return;
    if (widget.p.canBuy &&
        !widget.p.refreshing &&
        widget.p.catalog.keys.any(packs.containsKey)) {
      topUp();
    } else {
      toast(context, 'You need ${item.price - widget.w.coins} more coins.');
    }
  }

  Widget _preview(Item i, Color accent) {
    final color = switch (i) {
      Item.coral => const Color(0xffa13b22),
      Item.sea => const Color(0xff18558e),
      Item.blue => const Color(0xff3647d1),
      Item.rose => const Color(0xffcb4e4c),
      Item.first => const Color(0xff273146),
      Item.second => const Color(0xfff5a580),
      Item.rare => const Color(0xffc56d40),
      Item.twice => const Color(0xffd48300),
      _ => accent,
    };
    final icon = switch (i) {
      Item.first => Icons.contrast,
      Item.second => Icons.light_mode,
      Item.rare => Icons.celebration,
      Item.twice => Icons.bolt,
      Item.toolA => Icons.rounded_corner,
      Item.toolB => Icons.calendar_month,
      Item.toolC => Icons.hd,
      Item.rose || Item.blue => Icons.wallpaper,
      _ => Icons.palette,
    };
    return Finish(
      color,
      icon,
      scene: i.category == Category.wallpaper,
      swatch: i.category == Category.theme,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.w, p = widget.p;
    return ListenableBuilder(
      listenable: Listenable.merge([w, p]),
      builder: (context, _) => ShopCatalog(
        wallet: w,
        play: p,
        tone: w.tone,
        earn: 'Earn ${2 * w.multiplier} coins per new custom collage exported.',
        rewards: w.earned,
        tabs: const {
          Category.skin: ('Mats', Icons.contrast),
          Category.wallpaper: ('Scenes', Icons.landscape_outlined),
          Category.theme: ('Colors', Icons.palette_outlined),
          Category.tools: ('Tools', Icons.tune_rounded),
        },
        selected: category,
        onTab: (value) => setState(() => category = value),
        items: Item.values.where((i) => i.category == category).toList(),
        preview: (i) => _preview(i, w.tone),
        choose: choose,
        topUp: topUp,
        singleTitle: Item.rare.title,
        footer: [
          const SizedBox(height: 6),
          const Text(
            'Coins and app data stay on this device. Uninstalling clears them.',
            style: TextStyle(color: Color(0xff566478), fontSize: 13),
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: () =>
                showLicensePage(context: context, applicationName: appName),
            child: const Text('Licenses'),
          ),
        ],
      ),
    );
  }
}

Future<void> openShop(BuildContext context, Wallet w, Play p) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Shop')),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Shop(w, p),
              ),
            ),
          ),
        ),
      ),
    );
