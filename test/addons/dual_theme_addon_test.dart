import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_review/widgetbook_review.dart';

void main() {
  testWidgets(
      'DualThemeAddon renders both Light and Dark previews when enabled',
      (tester) async {
    final addon = DualThemeAddon(
      lightTheme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
    );
    final seenBrightness = <Brightness>[];

    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: addon.buildWithPreviewMode(
            previewMode: false,
            enabled: true,
            child: Builder(
              builder: (context) {
                seenBrightness.add(Theme.of(context).brightness);
                return const SizedBox(width: 400, height: 100);
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(seenBrightness, [Brightness.light, Brightness.dark]);

    final lightPos = tester.getTopLeft(find.text('Light'));
    final darkPos = tester.getTopLeft(find.text('Dark'));
    expect(lightPos.dy, equals(darkPos.dy));
    expect(darkPos.dx, greaterThan(lightPos.dx));
  });

  testWidgets(
      'DualThemeAddon returns single child when disabled, null state, or previewMode',
      (tester) async {
    final addon = DualThemeAddon(
      lightTheme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
    );

    // No WidgetbookState in context (e.g. testWidgetbook scenario).
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => addon.build(context, const Text('Single')),
        ),
      ),
    );
    expect(find.text('Single'), findsOneWidget);
    expect(find.text('Light'), findsNothing);

    // Disabled explicitly.
    await tester.pumpWidget(
      MaterialApp(
        home: addon.buildWithPreviewMode(
          previewMode: false,
          enabled: false,
          child: const Text('Disabled'),
        ),
      ),
    );
    expect(find.text('Disabled'), findsOneWidget);
    expect(find.text('Light'), findsNothing);

    // previewMode == true.
    await tester.pumpWidget(
      MaterialApp(
        home: addon.buildWithPreviewMode(
          previewMode: true,
          enabled: true,
          child: const Text('PreviewOnly'),
        ),
      ),
    );
    expect(find.text('PreviewOnly'), findsOneWidget);
    expect(find.text('Light'), findsNothing);
  });

  test('DualThemeAddon is registered in WidgetbookState effectiveAddons', () {
    final addon = DualThemeAddon(
      lightTheme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
    );
    final config = Config(
      addons: [
        MaterialThemeAddon({
          'Light': ThemeData.light(),
          'Dark': ThemeData.dark(),
        }),
        addon,
        ViewportAddon([Viewports.none]),
      ],
    );
    // ignore: invalid_use_of_internal_member
    final addons = WidgetbookState(config: config).effectiveAddons ?? const <Addon>[];
    final themeIndex = addons.indexWhere((a) => a is MaterialThemeAddon);
    final dualIndex = addons.indexWhere((a) => a is DualThemeAddon);
    final viewportIndex = addons.indexWhere((a) => a is ViewportAddon);

    expect(themeIndex, isNonNegative);
    expect(dualIndex, greaterThan(themeIndex));
    expect(viewportIndex, greaterThan(dualIndex));
  });
}
