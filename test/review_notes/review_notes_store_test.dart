import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:widgetbook_review/widgetbook_review.dart';

void main() {
  test('upsert persists, updates, and removes notes; blank note without pins/approved deletes', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ReviewNotesStore();
    await store.load();

    final note = ReviewNote(
      storyKey: '[screens]/auth/login_view::Default',
      componentName: 'LoginView',
      storyName: 'Default',
      severity: ReviewSeverity.issue,
      status: ReviewStatus.needsFix,
      pins: const [
        ReviewPin(
          x: 0.42,
          y: 0.78,
          themeLabel: 'Dark',
          note: 'Submit button clips on narrow width',
        ),
      ],
      modeSummary: 'Dark · 360px',
      updatedAt: DateTime.utc(2026, 12, 2, 22, 45),
    );
    await store.upsert(note);
    expect(
      store.noteFor(note.storyKey)?.pins.first.note,
      'Submit button clips on narrow width',
    );
    expect(store.noteFor(note.storyKey)?.pins, hasLength(1));

    final reloaded = ReviewNotesStore();
    await reloaded.load();
    expect(reloaded.allNotes, hasLength(1));
    expect(reloaded.allNotes.first.severity, ReviewSeverity.issue);
    expect(reloaded.allNotes.first.status, ReviewStatus.needsFix);
    expect(reloaded.allNotes.first.pins.first.x, closeTo(0.42, 0.001));

    // Approved status with empty pins is kept.
    await reloaded.upsert(
      note.copyWith(status: ReviewStatus.approved, pins: const []),
    );
    expect(reloaded.allNotes, hasLength(1));
    expect(reloaded.allNotes.first.status, ReviewStatus.approved);

    // Unreviewed with no pins is removed.
    await reloaded.upsert(
      note.copyWith(status: ReviewStatus.unreviewed, pins: const []),
    );
    expect(reloaded.allNotes, isEmpty);
  });

  test('ReviewNote.fromJson safely ignores legacy note key', () {
    final parsed = ReviewNote.fromJson({
      'storyKey': 'screens/legacy::Default',
      'componentName': 'Legacy',
      'storyName': 'Default',
      'note': 'Legacy story-level note',
      'severity': 'issue',
      'status': 'needsFix',
      'pins': const [],
      'modeSummary': 'Light',
      'updatedAt': '2026-12-02T22:45:00.000Z',
    });
    expect(parsed, isNotNull);
    expect(parsed!.storyKey, 'screens/legacy::Default');
    expect(parsed.status, ReviewStatus.needsFix);
    expect(parsed.toJson().containsKey('note'), isFalse);
  });

  test('requestScrollToStory notifies listeners and consumePendingScrollStoryKey consumes once', () {
    final store = ReviewNotesStore();
    var notified = 0;
    store.addListener(() => notified++);

    store.requestScrollToStory('screens/auth/login::Default');
    expect(notified, 1);
    expect(store.consumePendingScrollStoryKey(), 'screens/auth/login::Default');
    expect(store.consumePendingScrollStoryKey(), isNull);
  });

  test('load recovers cleanly from corrupt JSON in SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({
      ReviewNotesStore.storageKey: '{not valid json',
    });
    final store = ReviewNotesStore();
    await store.load();
    expect(store.allNotes, isEmpty);
  });

  test('exportReviewNotesMarkdown formats status and pins sorted by storyKey', () {
    final md = exportReviewNotesMarkdown(
      [
        ReviewNote(
          storyKey: 'b/Story::Two',
          componentName: 'B',
          storyName: 'Two',
          severity: ReviewSeverity.tweak,
          pins: const [ReviewPin(x: 0.1, y: 0.2, themeLabel: 'Light', note: 'Fix padding')],
          modeSummary: 'Light',
          updatedAt: DateTime.utc(2026, 12, 2),
        ),
        ReviewNote(
          storyKey: 'a/Story::One',
          componentName: 'A',
          storyName: 'One',
          severity: ReviewSeverity.issue,
          status: ReviewStatus.needsFix,
          pins: const [ReviewPin(x: 0.42, y: 0.78, themeLabel: 'Dark', note: 'Overflow error')],
          modeSummary: 'Dark · iPhone 12 Pro Max',
          updatedAt: DateTime.utc(2026, 12, 2),
        ),
      ],
      now: DateTime.utc(2026, 12, 2, 22, 45),
    );

    expect(md, contains('# Widgetbook Review Notes'));
    expect(md, contains('Exported: 2026-12-02 22:45'));
    expect(md.indexOf('## a/Story::One'), lessThan(md.indexOf('## b/Story::Two')));
    expect(md, contains('- **Status:** needsFix'));
    expect(md, contains('- **Severity:** issue'));
    expect(md, contains('- **Pins:** #1 Dark (42%, 78%): Overflow error'));
    expect(md, contains('- **Context:** Dark · iPhone 12 Pro Max'));
    expect(md, isNot(contains('- **Note:**')));
  });

  test('exportReviewNotesJson includes status, pins, and optional screenshotBase64', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ReviewNotesStore();
    await store.load();

    final note = ReviewNote(
      storyKey: 'a/Story::One',
      componentName: 'A',
      storyName: 'One',
      severity: ReviewSeverity.tweak,
      status: ReviewStatus.needsFix,
      pins: const [ReviewPin(x: 0.25, y: 0.5, themeLabel: 'Light')],
      modeSummary: 'Light',
      updatedAt: DateTime.utc(2026, 12, 2),
    );
    await store.upsert(note);
    store.setScreenshot(note.storyKey, Uint8List.fromList([1, 2, 3, 4]));

    final jsonStr = exportReviewNotesJson(
      store.allNotes,
      screenshots: store.screenshots,
      now: DateTime.utc(2026, 12, 2, 22, 45),
    );
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    final items = decoded['notes'] as List<dynamic>;
    expect(items, hasLength(1));
    final first = items.first as Map<String, dynamic>;
    expect(first['status'], 'needsFix');
    expect((first['pins'] as List).first['themeLabel'], 'Light');
    expect(first['screenshotBase64'], base64Encode([1, 2, 3, 4]));
  });

  test('ReviewPin.note serializes cleanly, stays backwards-compatible, and exports in Markdown/JSON', () {
    final legacyPin = ReviewPin.fromJson({
      'x': 0.25,
      'y': 0.5,
      'themeLabel': 'Light',
    });
    expect(legacyPin, isNotNull);
    expect(legacyPin!.note, '');
    expect(legacyPin.toJson().containsKey('note'), isFalse);

    const notedPin = ReviewPin(
      x: 0.42,
      y: 0.68,
      themeLabel: 'Dark',
      note: 'Button clips',
    );
    expect(notedPin.toJson()['note'], 'Button clips');
    final roundTripped = ReviewPin.fromJson(notedPin.toJson());
    expect(roundTripped?.note, 'Button clips');

    final note = ReviewNote(
      storyKey: 'a/Story::One',
      componentName: 'A',
      storyName: 'One',
      severity: ReviewSeverity.issue,
      status: ReviewStatus.needsFix,
      pins: const [notedPin],
      modeSummary: 'Light & Dark',
      updatedAt: DateTime.utc(2026, 12, 2),
    );

    final md = exportReviewNotesMarkdown([note]);
    expect(md, contains('- **Pins:** #1 Dark (42%, 68%): Button clips'));

    final decoded = jsonDecode(exportReviewNotesJson([note])) as Map<String, dynamic>;
    final pins = ((decoded['notes'] as List).first as Map<String, dynamic>)['pins'] as List;
    expect((pins.first as Map<String, dynamic>)['note'], 'Button clips');
  });

  test('syncs notes directly to markdown file on IO when markdownFilePathOverride is set', () async {
    SharedPreferences.setMockInitialValues({});
    final tempDir = await Directory.systemTemp.createTemp('widgetbook_md_sync_');
    addTearDown(() => tempDir.delete(recursive: true));
    final mdFile = File('${tempDir.path}/review_notes.md');

    final store = ReviewNotesStore(markdownFilePathOverride: mdFile.path);
    await store.load();

    await store.upsert(
      ReviewNote(
        storyKey: 'screens/auth/login',
        componentName: 'Login',
        storyName: 'Default',
        severity: ReviewSeverity.issue,
        status: ReviewStatus.needsFix,
        pins: const [ReviewPin(x: 0.5, y: 0.75, themeLabel: 'Dark', note: 'Too dim')],
        modeSummary: 'Light & Dark',
        updatedAt: DateTime.utc(2026, 12, 3),
      ),
    );

    expect(store.markdownFilePath, mdFile.absolute.path);
    expect(mdFile.existsSync(), isTrue);
    final content = await mdFile.readAsString();
    expect(content, contains('#1 Dark (50%, 75%): Too dim'));

    await store.clearAll();
    expect(await mdFile.readAsString(), contains('_No notes recorded._'));
  });

  test('concurrent load() and upsert() before load() completes preserve existing notes', () async {
    final existing = ReviewNote(
      storyKey: 'screens/existing::Default',
      componentName: 'Existing',
      storyName: 'Default',
      severity: ReviewSeverity.issue,
      status: ReviewStatus.needsFix,
      pins: const [ReviewPin(x: 0.2, y: 0.3, themeLabel: 'Light', note: 'Old pin')],
      modeSummary: 'Light & Dark',
      updatedAt: DateTime.utc(2026, 12, 2),
    );
    SharedPreferences.setMockInitialValues({
      ReviewNotesStore.storageKey: jsonEncode([existing.toJson()]),
    });

    final store = ReviewNotesStore();
    final load1 = store.load();
    final load2 = store.load();
    await store.upsert(
      ReviewNote(
        storyKey: 'screens/new::Default',
        componentName: 'New',
        storyName: 'Default',
        severity: ReviewSeverity.issue,
        status: ReviewStatus.needsFix,
        pins: const [ReviewPin(x: 0.7, y: 0.8, themeLabel: 'Dark', note: 'New pin')],
        modeSummary: 'Light & Dark',
        updatedAt: DateTime.utc(2026, 12, 3),
      ),
    );
    await Future.wait([load1, load2]);

    expect(store.allNotes, hasLength(2));
    expect(store.noteFor('screens/existing::Default')?.pins.first.note, 'Old pin');
    expect(store.noteFor('screens/new::Default')?.pins.first.note, 'New pin');
  });

  test('ReviewPin.target serializes cleanly, stays backwards-compatible, and exports in Markdown/JSON', () {
    final legacyPin = ReviewPin.fromJson({
      'x': 0.25,
      'y': 0.5,
      'themeLabel': 'Light',
    });
    expect(legacyPin, isNotNull);
    expect(legacyPin!.target, '');
    expect(legacyPin.toJson().containsKey('target'), isFalse);

    const targetedPin = ReviewPin(
      x: 0.4,
      y: 0.6,
      themeLabel: 'Light',
      note: 'Fix padding',
      target: 'ElevatedButton "Sign In" (Scaffold > Column > ElevatedButton)',
    );
    expect(
      targetedPin.toJson()['target'],
      'ElevatedButton "Sign In" (Scaffold > Column > ElevatedButton)',
    );
    final roundTripped = ReviewPin.fromJson(targetedPin.toJson());
    expect(
      roundTripped?.target,
      'ElevatedButton "Sign In" (Scaffold > Column > ElevatedButton)',
    );

    final note = ReviewNote(
      storyKey: 'a/Story::One',
      componentName: 'A',
      storyName: 'One',
      severity: ReviewSeverity.issue,
      status: ReviewStatus.needsFix,
      pins: const [targetedPin],
      modeSummary: 'Light & Dark',
      updatedAt: DateTime.utc(2026, 12, 2),
    );

    final md = exportReviewNotesMarkdown([note]);
    expect(
      md,
      contains(
        '#1 Light (40%, 60%) [ElevatedButton "Sign In" (Scaffold > Column > ElevatedButton)]: Fix padding',
      ),
    );

    final decoded =
        jsonDecode(exportReviewNotesJson([note])) as Map<String, dynamic>;
    final pins =
        ((decoded['notes'] as List).first as Map<String, dynamic>)['pins']
            as List;
    expect(
      (pins.first as Map<String, dynamic>)['target'],
      'ElevatedButton "Sign In" (Scaffold > Column > ElevatedButton)',
    );
  });
}
