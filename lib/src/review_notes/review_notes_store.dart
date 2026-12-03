import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'markdown_sync.dart';
import 'review_note.dart';
import 'review_notes_exporter.dart';

class ReviewNotesStore extends ChangeNotifier {
  ReviewNotesStore({this.markdownFilePathOverride});

  static const storageKey = 'widgetbook_review_notes_v1';

  final String? markdownFilePathOverride;
  final Map<String, ReviewNote> _notes = {};
  final Map<String, Uint8List> _screenshots = {};
  bool _loaded = false;
  Future<void>? _loadFuture;
  String? _markdownFilePath;
  String? _pendingScrollStoryKey;

  bool get isLoaded => _loaded;

  String? get markdownFilePath => _markdownFilePath;

  void requestScrollToStory(String storyKey) {
    _pendingScrollStoryKey = storyKey;
    notifyListeners();
  }

  String? consumePendingScrollStoryKey() {
    final key = _pendingScrollStoryKey;
    _pendingScrollStoryKey = null;
    return key;
  }

  Map<String, Uint8List> get screenshots => Map.unmodifiable(_screenshots);

  List<ReviewNote> get allNotes {
    final list = _notes.values.toList()
      ..sort((a, b) => a.storyKey.compareTo(b.storyKey));
    return List.unmodifiable(list);
  }

  ReviewNote? noteFor(String storyKey) => _notes[storyKey];

  Uint8List? screenshotFor(String storyKey) => _screenshots[storyKey];

  void setScreenshot(String storyKey, Uint8List pngBytes) {
    _screenshots[storyKey] = pngBytes;
    notifyListeners();
  }

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loadFuture ??= _doLoad();
  }

  Future<void> _doLoad() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      final loaded = <String, ReviewNote>{};

      if (raw != null && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            for (final item in decoded) {
              if (item is Map) {
                final parsed = ReviewNote.fromJson(
                  Map<String, dynamic>.from(item),
                );
                if (parsed != null && !parsed.isEmptyRecord) {
                  loaded[parsed.storyKey] = parsed;
                }
              }
            }
          }
        } catch (_) {
          // Ignore corrupt JSON and start with empty notes.
        }
      }

      for (final entry in loaded.entries) {
        _notes.putIfAbsent(entry.key, () => entry.value);
      }

      _loaded = true;
      notifyListeners();
    } finally {
      _loadFuture = null;
    }
  }

  Future<void> upsert(ReviewNote note) async {
    if (!_loaded) await load();
    if (note.isEmptyRecord) {
      await remove(note.storyKey);
      return;
    }

    _notes[note.storyKey] = note;
    notifyListeners();
    await _persist();
  }

  Future<void> remove(String storyKey) async {
    if (!_loaded) await load();
    final removedNote = _notes.remove(storyKey) != null;
    final removedShot = _screenshots.remove(storyKey) != null;
    if (removedNote || removedShot) {
      notifyListeners();
      await _persist();
    }
  }

  Future<void> clearAll() async {
    if (!_loaded) await load();
    if (_notes.isEmpty && _screenshots.isEmpty) return;
    _notes.clear();
    _screenshots.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final notes = allNotes;
    final encoded = jsonEncode(
      notes.map((e) => e.toJson()).toList(),
    );
    await prefs.setString(storageKey, encoded);
    final md = exportReviewNotesMarkdown(notes);
    final syncedPath = await writeMarkdownNotesFile(
      md,
      filePathOverride: markdownFilePathOverride,
    );
    if (syncedPath != null && syncedPath != _markdownFilePath) {
      _markdownFilePath = syncedPath;
      notifyListeners();
    }
  }
}
