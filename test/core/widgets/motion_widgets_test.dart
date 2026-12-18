import 'package:coffeeshop_mobile/app/theme/app_motion.dart';
import 'package:coffeeshop_mobile/app/theme/app_theme.dart';
import 'package:coffeeshop_mobile/core/widgets/bouncing_dots_loader.dart';
import 'package:coffeeshop_mobile/core/widgets/motion_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppMotion design contract', () {
    test('uses non-linear ease-out curves and 200-300ms durations', () {
      // 1. Easing: ease-out (bukan linear)
      expect(AppMotion.easeOut, isNot(Curves.linear));
      expect(AppMotion.easeOut.transform(0.5), greaterThan(0.5));

      // 2. Stagger: ±50 ms per item
      expect(AppMotion.staggerStep, const Duration(milliseconds: 50));
      expect(AppMotion.staggerDelay(0), Duration.zero);
      expect(AppMotion.staggerDelay(1), const Duration(milliseconds: 50));
      expect(AppMotion.staggerDelay(3), const Duration(milliseconds: 150));

      // 3. Press scale: 0.96
      expect(AppMotion.pressScale, 0.96);

      // 4. Durasi: 200–300 ms
      expect(AppMotion.fast.inMilliseconds, inInclusiveRange(200, 300));
      expect(AppMotion.normal.inMilliseconds, inInclusiveRange(200, 300));
      expect(AppMotion.medium.inMilliseconds, inInclusiveRange(200, 300));
      expect(AppMotion.menuOpen.inMilliseconds, inInclusiveRange(200, 300));
      expect(AppMotion.menuClose.inMilliseconds, inInclusiveRange(200, 300));
    });
  });

  testWidgets('PressableScale compresses to 0.96 on press and springs back to 1.0',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: PressableScale(
              child: Container(
                key: const Key('press_target'),
                width: 120,
                height: 48,
                color: Colors.brown,
              ),
            ),
          ),
        ),
      ),
    );

    final target = find.byKey(const Key('press_target'));
    final gesture = await tester.startGesture(tester.getCenter(target));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final pressedTransform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(PressableScale),
        matching: find.byType(Transform),
      ),
    );
    // Transform.scale(0.96) menskalakan sumbu X (storage[0]) dan Y (storage[5]) ke 0.96
    expect(pressedTransform.transform.storage[0], closeTo(0.96, 0.01));
    expect(pressedTransform.transform.storage[5], closeTo(0.96, 0.01));

    await gesture.up();
    await tester.pumpAndSettle();

    final releasedTransform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(PressableScale),
        matching: find.byType(Transform),
      ),
    );
    expect(releasedTransform.transform.storage[0], closeTo(1.0, 0.005));
    expect(releasedTransform.transform.storage[5], closeTo(1.0, 0.005));
  });

  testWidgets('StaggeredListItem reveals items sequentially with 50ms stagger',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: const [
              StaggeredListItem(index: 0, child: Text('Item 0')),
              StaggeredListItem(index: 2, child: Text('Item 2')),
            ],
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 60));
    final op0 = tester.widget<Opacity>(
      find.ancestor(of: find.text('Item 0'), matching: find.byType(Opacity)).first,
    );
    final op2 = tester.widget<Opacity>(
      find.ancestor(of: find.text('Item 2'), matching: find.byType(Opacity)).first,
    );
    // Item 0 sudah mulai muncul sementara Item 2 masih menunggu delay 100ms
    expect(op0.opacity, greaterThan(op2.opacity));

    await tester.pumpAndSettle();
    final op2Final = tester.widget<Opacity>(
      find.ancestor(of: find.text('Item 2'), matching: find.byType(Opacity)).first,
    );
    expect(op2Final.opacity, 1.0);
  });

  testWidgets('OriginMenuButton opens anchored menu from button origin and returns choice',
      (WidgetTester tester) async {
    String? selected;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          appBar: AppBar(
            actions: [
              OriginMenuButton<String>(
                key: const Key('origin_menu_trigger'),
                actions: const [
                  OriginMenuAction(value: 'edit', label: 'Ubah Item'),
                  OriginMenuAction(
                    value: 'delete',
                    label: 'Hapus Item',
                    isDestructive: true,
                  ),
                ],
                onSelected: (val) => selected = val,
              ),
            ],
          ),
          body: const SizedBox.shrink(),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('origin_menu_trigger')));
    await tester.pumpAndSettle();

    expect(find.text('Ubah Item'), findsOneWidget);
    expect(find.text('Hapus Item'), findsOneWidget);

    // Pastikan ScaleTransition memiliki origin alignment topRight (dari tombol AppBar kanan)
    final scaleTransition = tester.widget<ScaleTransition>(
      find
          .ancestor(
            of: find.text('Ubah Item'),
            matching: find.byType(ScaleTransition),
          )
          .first,
    );
    expect(scaleTransition.alignment, Alignment.topRight);

    await tester.tap(find.text('Ubah Item'));
    await tester.pumpAndSettle();

    expect(selected, 'edit');
  });

  testWidgets('BouncingDotsLoader renders 3 animated dots and bounces smoothly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: BouncingDotsLoader(dotCount: 3),
          ),
        ),
      ),
    );

    final dots = find.descendant(
      of: find.byType(BouncingDotsLoader),
      matching: find.byType(Container),
    );
    expect(dots, findsNWidgets(3));

    await tester.pump(const Duration(milliseconds: 220));
    final transforms = tester.widgetList<Transform>(
      find.descendant(
        of: find.byType(BouncingDotsLoader),
        matching: find.byType(Transform),
      ),
    );
    // Minimal ada satu dot yang sedang terangkat (dy < 0)
    final hasLiftedDot = transforms.any((t) => t.transform.storage[13] < -0.5);
    expect(hasLiftedDot, isTrue);
  });
}
