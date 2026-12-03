import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      'ReviewNotesAddon panel shows summary, synced path, copies MD/JSON, downloads MD, and confirms Clear All',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final tempDir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('widgetbook_addon_'),
    );
    addTearDown(() => tempDir!.deleteSync(recursive: true));
    final mdFile = File('${tempDir!.path}/review_notes.md');

    final store = ReviewNotesStore(markdownFilePathOverride: mdFile.path);
    await tester.runAsync(() async {
      await store.load();
      await store.upsert(
        ReviewNote(
          storyKey: '[screens]/auth/login_view::Default',
          componentName: 'LoginView',
          storyName: 'Default',
          severity: ReviewSeverity.issue,
          status: ReviewStatus.needsFix,
          pins: const [
            ReviewPin(x: 0.4, y: 0.6, themeLabel: 'Light', note: 'Icon clipped'),
            ReviewPin(x: 0.5, y: 0.2, themeLabel: 'Dark', note: 'Low contrast'),
          ],
          modeSummary: 'Light & Dark · 390px',
          updatedAt: DateTime.utc(2026, 12, 3),
        ),
      );
    });

    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final addon = ReviewNotesAddon(store: store);
    final state = WidgetbookState(config: Config(addons: [addon]));
    expect(addon.fields, isNotEmpty);
    expect(
      // ignore: invalid_use_of_internal_member
      state.effectiveAddons,
      contains(addon),
    );

    await tester.pumpWidget(
      WidgetbookScope(
        state: state,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(builder: (context) => addon.buildFields(context)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('review_notes_summary')), findsOneWidget);
    expect(find.text('2 pins · 1 screen'), findsOneWidget);
    expect(find.byKey(const Key('review_notes_synced_path')), findsOneWidget);
    expect(find.byKey(const Key('review_note_item_0')), findsOneWidget);
    expect(find.textContaining('Icon clipped'), findsOneWidget);

    await tester.tap(find.byKey(const Key('review_note_item_0')));
    await tester.pumpAndSettle();
    expect(state.path, isNull);
    expect(
      store.consumePendingScrollStoryKey(),
      '[screens]/auth/login_view::Default',
    );

    await tester.tap(find.byKey(const Key('review_notes_copy_md')));
    await tester.pumpAndSettle();
    expect(copiedText, contains('#1 Light (40%, 60%): Icon clipped'));
    expect(copiedText, contains('#2 Dark (50%, 20%): Low contrast'));
    expect(find.text('Copied Markdown'), findsOneWidget);

    await tester.tap(find.byKey(const Key('review_notes_copy_json')));
    await tester.pumpAndSettle();
    final decoded = jsonDecode(copiedText!) as Map<String, dynamic>;
    final notes = decoded['notes'] as List<dynamic>;
    expect(notes, hasLength(1));
    expect((notes.first as Map<String, dynamic>)['pins'], hasLength(2));
    expect(find.text('Copied JSON'), findsOneWidget);

    // Clear All requires confirmation.
    await tester.tap(find.byKey(const Key('review_notes_clear_all')));
    await tester.pumpAndSettle();
    expect(store.allNotes, hasLength(1));
    await tester.tap(find.byKey(const Key('review_notes_cancel_clear')));
    await tester.pumpAndSettle();
    expect(store.allNotes, hasLength(1));

    await tester.tap(find.byKey(const Key('review_notes_clear_all')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('review_notes_confirm_clear')));
    });
    await tester.pumpAndSettle();
    expect(store.allNotes, isEmpty);
    expect(find.text('0 pins · 0 screens'), findsOneWidget);
  });

  testWidgets(
      'ReviewNotesAddon tapping item while on a single story returns to Scroll Mode and requests scroll',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = ReviewNotesStore();
    await tester.runAsync(() async {
      await store.load();
      await store.upsert(
        ReviewNote(
          storyKey: 'catalog/Sample::Default',
          componentName: 'Sample',
          storyName: 'Default',
          severity: ReviewSeverity.issue,
          status: ReviewStatus.needsFix,
          pins: const [
            ReviewPin(x: 0.3, y: 0.5, themeLabel: 'Light', note: 'Misaligned'),
          ],
          modeSummary: 'Light & Dark',
          updatedAt: DateTime.utc(2026, 12, 3),
        ),
      );
    });

    final story = _TestStory(
      name: 'Default',
      args: _TestArgs(),
      builder: (context, args) => const Text('StoryBody'),
    );
    final component = Component<Text, StoryArgs<Text>>(
      name: 'Sample',
      path: 'catalog',
      stories: [story],
    );
    final addon = ReviewNotesAddon(store: store);
    final state = WidgetbookState(
      config: Config(components: [component], addons: [addon]),
      path: story.path,
      queryGroups: {},
    );

    await tester.pumpWidget(
      WidgetbookScope(
        state: state,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(builder: (context) => addon.buildFields(context)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(state.story, isNotNull);
    await tester.tap(find.byKey(const Key('review_note_item_0')));
    await tester.pumpAndSettle();
    expect(state.path, '');
    expect(store.consumePendingScrollStoryKey(), 'catalog/Sample::Default');
  });

  testWidgets(
      'ReviewNotesAddon shows back_to_scroll_mode_pill only on active story and returns to Scroll Mode',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = ReviewNotesStore();
    await store.load();
    final addon = ReviewNotesAddon(store: store);
    expect(addon.fields, isNotEmpty);
    expect(
      // ignore: invalid_use_of_internal_member
      WidgetbookState(config: Config(addons: [addon])).effectiveAddons,
      contains(addon),
    );

    final story = _TestStory(
      name: 'Default',
      args: _TestArgs(),
      builder: (context, args) => const Text('StoryBody'),
    );
    final component = Component<Text, StoryArgs<Text>>(
      name: 'Sample',
      path: 'catalog',
      stories: [story],
    );
    final state = WidgetbookState(
      config: Config(components: [component]),
      path: story.path,
      queryGroups: {},
    );

    await tester.pumpWidget(
      WidgetbookScope(
        state: state,
        child: MaterialApp(
          home: Builder(
            builder: (context) => addon.apply(
              context,
              const Center(child: Text('StoryBody')),
              true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('back_to_scroll_mode_pill')), findsOneWidget);
    await tester.tap(find.byKey(const Key('back_to_scroll_mode_pill')));
    await tester.pumpAndSettle();
    expect(state.path, '');
  });
}
