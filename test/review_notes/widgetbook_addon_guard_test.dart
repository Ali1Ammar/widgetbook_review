import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:widgetbook/widgetbook.dart';
// ignore: implementation_imports
import 'package:widgetbook/src/core/state/widgetbook_scope.dart';
import 'package:widgetbook_review/widgetbook_review.dart';

class _TestArgs extends StoryArgs<Text> {
  @override
  List<Arg> get list => const [];
}

class _TestStory extends Story<Text, _TestArgs> {
  _TestStory({
    required super.name,
    required super.args,
    required super.builder,
  });
}

void main() {
  testWidgets(
      'ReviewNotesAddon skips back pill when WidgetbookState is null, previewMode is true, or on home',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final story = _TestStory(
      name: 'Default',
      args: _TestArgs(),
      builder: (context, args) => const Text('Story'),
    );
    final component = Component<Text, StoryArgs<Text>>(
      name: 'Sample',
      path: 'catalog',
      stories: [story],
    );
    final addon = ReviewNotesAddon(store: ReviewNotesStore());
    final config = Config(
      components: [component],
      addons: [addon],
    );

    // No WidgetbookScope in tree (matches testWidgetbook / Scenario runner).
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => addon.apply(context, const Text('Story'), true),
        ),
      ),
    );
    expect(find.byKey(const Key('back_to_scroll_mode_pill')), findsNothing);
    expect(find.text('Story'), findsOneWidget);

    // previewMode: true -> no back pill even if story is set.
    await tester.pumpWidget(
      WidgetbookScope(
        state: WidgetbookState(
          config: config,
          path: story.path,
          previewMode: true,
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) =>
                addon.apply(context, const Text('Story'), true),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('back_to_scroll_mode_pill')), findsNothing);

    // previewMode: false, home (no story selected) -> no back pill.
    await tester.pumpWidget(
      WidgetbookScope(
        state: WidgetbookState(
          config: config,
          previewMode: false,
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) =>
                addon.apply(context, const Text('Home'), true),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('back_to_scroll_mode_pill')), findsNothing);
  });
}
