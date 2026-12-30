import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'factory_test.dart';
import 'package:app_framefable/main.dart';
import 'package:app_framefable/config.dart';
import 'package:app_framefable/ui.dart';
import 'package:app_framefable/wallet.dart';
import 'package:app_framefable/activity.dart';

Future<void> boot(WidgetTester t, Wallet w) async {
  await initialize(w);
  await t.pumpWidget(Root(w, FakePlay(w)));
  await t.pumpAndSettle();
}

void main() {
  test('Layouts stay inside the export area and do not overlap', () {
    for (int i = 0; i < 6; i++) {
      final zones = areas(i, 590, 10);
      for (final a in zones) {
        expect(a.left, greaterThanOrEqualTo(0));
        expect(a.bottom, lessThanOrEqualTo(600));
        for (final b in zones) {
          if (a != b) expect(a.overlaps(b), false);
        }
      }
    }
  });
  testWidgets('Change layout, rotate, undo, cancel reset and reload', (
    t,
  ) async {
    final w = Wallet(Memory());
    await boot(t, w);
    await t.drag(find.byType(ListView).first, const Offset(0, -340));
    await t.pumpAndSettle();
    await tap(t, find.text('Grid'));
    await tap(t, find.byTooltip('Rotate'));
    expect(w.value('cells')[0]['turn'], 1);
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Undo'));
    expect(w.value('cells')[0]['turn'], 0);
    t
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(300);
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Reset collage'));
    await tap(t, find.text('Cancel'));
    await t.pumpWidget(const SizedBox());
    await boot(t, Wallet(w.box));
    expect(w.value('layout'), 4);
  });
  testWidgets(
    'Use each Shop option from a compact phone, return to home and reset',
    (t) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final w = Wallet(Memory());
      await w.deliver(packs.keys.last, 'test');

      await boot(t, w);
      for (final item in Item.values) {
        await tap(t, find.byTooltip('Shop'));
        final section = switch (item.category) {
          Category.theme => 'Colors',
          Category.skin => 'Mats',
          Category.wallpaper => 'Scenes',
          Category.tools => 'Tools',
        };
        await tap(t, find.text(section));
        final button = find.byKey(ValueKey(item.name));
        if (button.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            button,
            110,
            scrollable: find.byType(Scrollable).last,
          );
        }
        await tap(t, button);
        expect(w.active(item), true);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(
          Theme.of(t.element(find.byType(Home))).colorScheme.primary,
          w.tone,
        );
        if (item.category == Category.wallpaper) expect(w.tint, isNotNull);
        if (item == Item.twice) expect(w.multiplier, 2);

        final b = t
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((e) => e.painter)
            .whereType<Board>()
            .first;
        if (item.category == Category.skin) {
          expect(b.mat, [Item.first, Item.second, Item.rare].indexOf(item) + 1);
        }
        if (item == Item.toolA) expect(b.rounded, true);
        if (item == Item.toolB) expect(b.stamp, true);
        if (item == Item.toolC) {
          t
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .jumpTo(300);
          await t.pumpAndSettle();
          expect(find.textContaining('3000'), findsOneWidget);
        }
      }
      await w.resetLook();
      await t.pumpAndSettle();
      expect(w.tint, isNull);
      t.view.physicalSize = const Size(640, 320);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
}
