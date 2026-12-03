import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widgetbook_review/widgetbook_review.dart';
import 'package:widgetbook_review_example/main.dart';

void main() {
  testWidgets(
    'ScrollGalleryPage renders SignInCard and SummaryCard with Light & Dark previews',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final store = ReviewNotesStore();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScrollGalleryPage(
              components: demoComponents,
              store: store,
              lightTheme: ThemeData.light(useMaterial3: true),
              darkTheme: ThemeData.dark(useMaterial3: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('SignInCard'), findsOneWidget);
      expect(find.textContaining('SummaryCard'), findsOneWidget);
      expect(find.text('Light'), findsWidgets);
      expect(find.text('Dark'), findsWidgets);
      expect(find.byType(SignInCard), findsNWidgets(2));
      expect(find.byType(SummaryCard), findsNWidgets(2));
    },
  );
}
