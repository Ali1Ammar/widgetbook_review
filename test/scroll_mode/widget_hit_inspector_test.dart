import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widgetbook_review/widgetbook_review.dart';

void main() {
  testWidgets(
      'inspectWidgetAtPoint extracts widget type, key, text, and breadcrumb even inside IgnorePointer and FittedBox',
      (tester) async {
    final previewKey = GlobalKey();
    final buttonKey = const ValueKey<String>('sign_in_btn');

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 195,
            height: 422,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: 390,
                height: 844,
                child: IgnorePointer(
                  child: SizedBox.expand(
                    key: previewKey,
                    child: Scaffold(
                      body: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton(
                            key: buttonKey,
                            onPressed: () {},
                            child: const Padding(
                              padding: EdgeInsets.all(8),
                              child: Text('Sign In'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final textCenter = tester.getCenter(find.text('Sign In'));
    final hitInfo = inspectWidgetAtPoint(previewKey.currentContext, textCenter);

    expect(hitInfo, isNotNull);
    expect(hitInfo!.widgetType, 'Text');
    expect(hitInfo.widgetKey, 'sign_in_btn');
    expect(hitInfo.text, 'Sign In');
    expect(hitInfo.breadcrumb, contains('Scaffold'));
    expect(hitInfo.breadcrumb, contains('Column'));
    expect(hitInfo.breadcrumb, contains('ElevatedButton'));
    expect(hitInfo.breadcrumb, endsWith('Text'));
    expect(hitInfo.shortLabel, contains('Text'));
    expect(hitInfo.shortLabel, contains('Sign In'));
    expect(hitInfo.targetSummary, contains('Scaffold'));
  });

  testWidgets('inspectWidgetAtPoint returns null outside preview bounds',
      (tester) async {
    final previewKey = GlobalKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 100,
            height: 100,
            child: IgnorePointer(
              child: SizedBox.expand(
                key: previewKey,
                child: const ColoredBox(color: Colors.red),
              ),
            ),
          ),
        ),
      ),
    );

    final hitInfo = inspectWidgetAtPoint(
      previewKey.currentContext,
      const Offset(250, 250),
    );
    expect(hitInfo, isNull);
  });

  testWidgets(
      'inspectWidgetAtPoint skips Transform and AnimatedContainer wrappers',
      (tester) async {
    final previewKey = GlobalKey();
    final boxKey = GlobalKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: IgnorePointer(
              child: SizedBox.expand(
                key: previewKey,
                child: Center(
                  child: ElevatedButton(
                    onPressed: () {},
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 100),
                      child: Transform.scale(
                        scale: 1.0,
                        child: SizedBox(
                          key: boxKey,
                          width: 120,
                          height: 44,
                          child: const Center(child: Text('Continue')),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Click near the left edge of the SizedBox (outside the centered Text).
    final topLeft = tester.getTopLeft(find.byKey(boxKey));
    final hitInfo = inspectWidgetAtPoint(
      previewKey.currentContext,
      topLeft + const Offset(4, 22),
    );

    expect(hitInfo, isNotNull);
    expect(hitInfo!.widgetType, anyOf('ElevatedButton', 'Text'));
    expect(hitInfo.text, 'Continue');
    expect(hitInfo.breadcrumb, contains('ElevatedButton'));
    expect(hitInfo.breadcrumb, isNot(contains('Transform')));
    expect(hitInfo.breadcrumb, isNot(contains('AnimatedContainer')));
  });
}
