import 'coin_hud.dart';
import 'dart:ui' as ui;
import 'dart:math';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'wallet.dart';
import 'play.dart';
import 'shop.dart';
import 'ui.dart';

Future<void> initialize(Wallet w) async {}

class Home extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Home(this.w, this.p, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

const bridge = MethodChannel('FrameFable/export');
const layouts = ['Diptych', 'Stack', 'Feature', 'Triptych', 'Grid', 'Solo'];
List<Rect> areas(int type, double side, double margin) {
  final half = side / 2, third = side / 3;
  Rect r(double x, double y, double w, double h) => Rect.fromLTWH(
    x,
    y,
    w,
    h,
  ).deflate(margin / 2).translate(margin / 2, margin / 2);
  return switch (type) {
    0 => [r(0, 0, half, side), r(half, 0, half, side)],
    1 => [r(0, 0, side, half), r(0, half, side, half)],
    2 => [
      r(0, 0, side, half),
      r(0, half, half, half),
      r(half, half, half, half),
    ],
    3 => [for (int i = 0; i < 3; i++) r(i * third, 0, third, side)],
    4 => [
      for (int i = 0; i < 4; i++)
        r((i % 2) * half, (i ~/ 2) * half, half, half),
    ],
    _ => [r(0, 0, side, side)],
  };
}

Map blank(int i) => {
  'uri': '',
  'zoom': i == 0 ? 1.0 : 2.0,
  'x': i.isOdd ? -1.0 : 1.0,
  'y': i == 0 ? -.6 : 1.0,
  'turn': 0,
  'mono': false,
};

class Board extends CustomPainter {
  final int layout, mat;
  final double spacing;
  final bool rounded, stamp;
  final List<Map> cells;
  final Map<String, ui.Image> images;
  Board(
    this.layout,
    this.mat,
    this.spacing,
    this.rounded,
    this.stamp,
    this.cells,
    this.images,
  );
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 600);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 600, 600),
      Paint()
        ..color = Color([0xfffffdf6, 0xff181822, 0xffffc097, 0xffffe98f][mat]),
    );
    if (mat == 3) {
      final random = Random(65);
      for (int i = 0; i < 2300; i++) {
        c.drawCircle(
          Offset(random.nextDouble() * 600, random.nextDouble() * 600),
          2.3,
          Paint()..color = Color([0xfff04634, 0xff243f99, 0xfffffaf0][i % 3]),
        );
      }
    }
    final boxes = areas(layout, 600 - spacing, spacing);
    for (int i = 0; i < boxes.length; i++) {
      final e = cells[i];
      final box = boxes[i];
      final im = images[e['uri']];
      c.save();
      c.clipRRect(
        RRect.fromRectAndRadius(box, Radius.circular(rounded ? 27 : 0)),
      );
      if (im != null) {
        final int turn = e['turn'];
        final odd = turn.isOdd;
        final scale =
            max(
              box.width / (odd ? im.height : im.width),
              box.height / (odd ? im.width : im.height),
            ) *
            e['zoom'];
        final double width = im.width * scale, height = im.height * scale;
        c.translate(
          box.center.dx - ((odd ? height : width) - box.width) * e['x'] / 2,
          box.center.dy - ((odd ? width : height) - box.height) * e['y'] / 2,
        );
        c.rotate(turn * pi / 2);
        final p = Paint()..filterQuality = FilterQuality.medium;
        if (e['mono']) {
          p.colorFilter = const ColorFilter.matrix([
            .21,
            .72,
            .07,
            0,
            0,
            .21,
            .72,
            .07,
            0,
            0,
            .21,
            .72,
            .07,
            0,
            0,
            0,
            0,
            0,
            1,
            0,
          ]);
        }
        c.drawImageRect(
          im,
          Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
          Rect.fromCenter(center: Offset.zero, width: width, height: height),
          p,
        );
      } else {
        c.drawRect(box, Paint()..color = Colors.black12);
      }
      c.restore();
    }
    if (stamp) {
      final text = TextPainter(
        text: TextSpan(
          text: dayKey(DateTime.now()),
          style: txt(
            18,
            Colors.white,
          ).copyWith(backgroundColor: Colors.black87),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(c, const Offset(430, 540));
      text.dispose();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Board b) => true;
}

class _HomeState extends State<Home> {
  Wallet get w => widget.w;
  late List<Map> cells = List<Map>.from(
    w.value('cells') ?? List.generate(4, blank),
  );
  late int layout = w.value('layout') ?? 2;
  late double spacing = (w.value('gap') ?? 10).toDouble();
  int active = 0;
  double start = 1;
  bool busy = false;
  final images = <String, ui.Image>{};
  final past = <String>[];
  int get mat => w.active(Item.first)
      ? 1
      : w.active(Item.second)
      ? 2
      : w.active(Item.rare)
      ? 3
      : 0;
  int get count => areas(layout, 1, 0).length;
  Board get board => Board(
    layout,
    mat,
    spacing,
    w.active(Item.toolA),
    w.active(Item.toolB),
    cells,
    images,
  );
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final v in images.values) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> read(String uri) async {
    if (images.containsKey(uri)) return;
    final data = uri == ''
        ? (await rootBundle.load('assets/landscape.jpg')).buffer.asUint8List()
        : (await bridge.invokeMethod<Uint8List>('read', {'uri': uri}))!;
    final codec = await ui.instantiateImageCodec(data);
    final im = (await codec.getNextFrame()).image;
    codec.dispose();
    if (!mounted || images.containsKey(uri)) {
      im.dispose();
      return;
    }
    setState(() => images[uri] = im);
  }

  Future<void> load() async {
    for (final uri in cells.map((e) => e['uri'] as String).toSet()) {
      try {
        await read(uri);
      } catch (_) {
        if (mounted) toast(context, 'Image unavailable. Replace it to export.');
      }
    }
  }

  void stash() {
    past.add(jsonEncode([cells, layout, spacing]));
    if (past.length > 12) past.removeAt(0);
  }

  void persist() {
    final copy = jsonDecode(jsonEncode(cells));
    final l = layout;
    final g = spacing;
    w.change((s, list) {
      s['app.cells'] = copy;
      s['app.layout'] = l;
      s['app.gap'] = g;
    });
  }

  void change(VoidCallback f) {
    stash();
    setState(f);
    persist();
  }

  void undo() {
    final old = jsonDecode(past.removeLast());
    setState(() {
      cells = List<Map>.from(old[0]);
      layout = old[1];
      spacing = old[2];
      active = 0;
    });
    persist();
    load();
  }

  Future<void> pick() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final uri = await bridge.invokeMethod<String>('pick');
      if (uri == null || !mounted) return;
      await read(uri);
      if (!mounted) return;
      final old = cells[active]['uri'];
      change(
        () => cells[active] = {...blank(0), 'uri': uri, 'x': 0.0, 'y': 0.0},
      );
      if (old != '' && !cells.any((e) => e['uri'] == old)) {
        past.clear();
        images.remove(old)?.dispose();
        await bridge.invokeMethod('forget', {'uri': old});
      }
    } catch (_) {
      if (mounted) {
        toast(context, 'Choose a local photo that Android can open.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset the collage?'),
        content: const Text(
          'This removes the layout and releases access to your photos. Original images stay on your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final old = cells.map((v) => v['uri']).toSet()..remove('');
    setState(() {
      past.clear();
      cells = List.generate(4, blank);
      active = 0;
      layout = 2;
      spacing = 10;
    });
    persist();
    load();
    for (final uri in old) {
      images.remove(uri)?.dispose();
      await bridge.invokeMethod('forget', {'uri': uri});
    }
  }

  Future<void> export() async {
    if (busy) return;
    if (cells.take(count).any((v) => !images.containsKey(v['uri']))) {
      toast(context, 'Check that all photos are available.');
      return;
    }
    setState(() => busy = true);
    try {
      final id = sha256
          .convert(
            utf8.encode(jsonEncode([layout, spacing, ...cells.take(count)])),
          )
          .toString();
      final px = w.active(Item.toolC) ? 3000 : 1800;
      final rec = ui.PictureRecorder();
      board.paint(Canvas(rec), Size.square(px.toDouble()));
      final pic = rec.endRecording();
      final im = await pic.toImage(px, px);
      pic.dispose();
      final data = await im.toByteData(format: ui.ImageByteFormat.png);
      im.dispose();
      final ok = await bridge.invokeMethod<bool>('save', {
        'bytes': data!.buffer.asUint8List(),
        'name': 'FrameFable-${uid()}.png',
      });
      if (ok == true) {
        if (cells.take(count).any((v) => v['uri'] != '')) {
          await w.change((s, l) {
            if (s['export.$id'] == null) {
              s['export.$id'] = true;
              w.reward(s);
            }
          });
        }
        if (mounted) toast(context, 'Saved $px × $px PNG');
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not export PNG. Try another folder.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget preview(double side) {
    final rects = areas(layout, 600 - spacing, spacing);
    int? hit(Offset o) {
      final i = rects.indexWhere((r) => r.contains(o * 600 / side));
      return i < 0 ? null : i;
    }

    final box = rects[active];
    return SizedBox.square(
      dimension: side,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const Key('collage'),
              onTapUp: (v) =>
                  setState(() => active = hit(v.localPosition) ?? active),
              onScaleStart: (e) {
                stash();
                setState(() => active = hit(e.localFocalPoint) ?? active);
                start = cells[active]['zoom'];
              },
              onScaleUpdate: (e) => setState(() {
                final v = cells[active];
                v['zoom'] = (start * e.scale).clamp(1.0, 5.0);
                v['x'] = (v['x'] - e.focalPointDelta.dx * 4 / side).clamp(
                  -1.0,
                  1.0,
                );
                v['y'] = (v['y'] - e.focalPointDelta.dy * 4 / side).clamp(
                  -1.0,
                  1.0,
                );
              }),
              onScaleEnd: (_) => persist(),
              child: CustomPaint(painter: board),
            ),
          ),
          Positioned.fromRect(
            rect: Rect.fromLTRB(
              box.left * side / 600,
              box.top * side / 600,
              box.right * side / 600,
              box.bottom * side / 600,
            ),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: w.tone, width: 2),
                  borderRadius: BorderRadius.circular(
                    w.active(Item.toolA) ? side * .045 : 0,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: box.left * side / 600 + 4,
            top: box.top * side / 600 + 4,
            child: IconButton.filled(
              tooltip: 'Choose photo',
              onPressed: pick,
              icon: const Icon(Icons.add_photo_alternate_outlined),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cell = cells[active];
    final side = min(520.0, MediaQuery.sizeOf(context).width - 32);
    return Scaffold(
      backgroundColor: Color.alphaBlend(
        w.tint?.withValues(alpha: .16) ?? Colors.transparent,
        const Color(0xfff4efe8),
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'FrameFable',
                      style: txt(22, ink, 950).copyWith(letterSpacing: -1),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Undo',
                    onPressed: past.isEmpty ? null : undo,
                    icon: const Icon(Icons.undo),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: export,
                    child: const Text('Export'),
                  ),
                  const SizedBox(width: 6),
                  CoinButton(w, () => openShop(context, w, widget.p)),
                ],
              ),
              if (busy) const LinearProgressIndicator(),
              gap,
              Center(child: preview(side)),
              Text(
                cells.take(count).any((e) => e['uri'] == '')
                    ? 'Sample photo • Tap + to replace'
                    : 'Drag to crop • Pinch to zoom',
                textAlign: TextAlign.center,
                style: txt(13, mist),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    tooltip: 'Rotate',
                    onPressed: () =>
                        change(() => cell['turn'] = (cell['turn'] + 1) % 4),
                    icon: const Icon(Icons.rotate_right),
                  ),
                  IconButton(
                    tooltip: 'Monochrome',
                    onPressed: () => change(() => cell['mono'] = !cell['mono']),
                    icon: Icon(
                      Icons.filter_b_and_w,
                      color: cell['mono'] ? w.tone : ink,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Swap next',
                    onPressed: count == 1
                        ? null
                        : () => change(() {
                            final next = (active + 1) % count;
                            cells[active] = cells[next];
                            cells[next] = cell;
                            active = next;
                          }),
                    icon: const Icon(Icons.swap_horiz),
                  ),
                  IconButton(
                    tooltip: 'Reset crop',
                    onPressed: () => change(() {
                      cell['zoom'] = 1.0;
                      cell['x'] = 0.0;
                      cell['y'] = 0.0;
                    }),
                    icon: const Icon(Icons.crop_free),
                  ),
                  IconButton(
                    tooltip: 'Reset collage',
                    onPressed: reset,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
              SizedBox(
                height: 86,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (int i = 0; i < layouts.length; i++)
                      InkWell(
                        onTap: () => change(() {
                          active = 0;
                          layout = i;
                        }),
                        child: SizedBox(
                          width: 82,
                          child: Column(
                            children: [
                              SizedBox.square(
                                dimension: 46,
                                child: Stack(
                                  children: [
                                    for (final box in areas(i, 44, 2))
                                      Positioned.fromRect(
                                        rect: box,
                                        child: ColoredBox(
                                          color: i == layout
                                              ? w.tone
                                              : const Color(0xffbbb3ad),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                layouts[i],
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: txt(13, i == layout ? w.tone : mist),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                children: [
                  Text('Spacing', style: txt(15)),
                  Expanded(
                    child: Slider(
                      value: spacing,
                      max: 34,
                      onChangeStart: (_) => stash(),
                      onChanged: (v) => setState(() => spacing = v),
                      onChangeEnd: (_) => persist(),
                    ),
                  ),
                  Text('${spacing.round()}'),
                ],
              ),
              Text(
                'PNG   /   ${w.active(Item.toolC) ? 3000 : 1800} px',
                textAlign: TextAlign.center,
                style: txt(12, mist),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
