# widgetbook_review

Reusable Widgetbook 4 extensions for side-by-side Light/Dark UI review, right-click `(x, y)` pin annotations with widget-tree inspection, and Markdown/JSON export.

![Scroll Mode, Pin Notes, and Review Notes Addon](https://raw.githubusercontent.com/Ali1Ammar/widgetbook_review/main/doc/screenshots/scroll_mode_overview.png)

## Features

- **`ScrollGalleryPage` (`Config.home`):** Displays stories in a virtualized scroll gallery sized to 85% viewport height (15% peek for the next item), with Light & Dark previews side-by-side and a per-card sidebar (`Approve`, `Needs Fix`, `Open`, and clickable pins).
- **Right-click `(x, y)` pin notes:** Secondary-clicking any preview opens a Figma-style anchored popover at the cursor and uses `inspectWidgetAtPoint` (`BoxHitTestResult` + `DebugCreator`) to attach widget type, key, text snippet, and breadcrumb context to each `ReviewPin`.
- **`ReviewNotesAddon`:** Adds a **Review notes** section to Widgetbook's **Addons** panel to list all pinned stories, jump to a story inside Scroll Mode, copy/download Markdown or JSON, and clear notes. Also renders a **Scroll Mode** pill to return from single-story view.
- **`DualThemeAddon` & `ScrollModeAddon`:** Side-by-side Light/Dark preview addon for individual stories and category/status filtering (`ScrollGalleryFilter`, `ScrollStatusFilter`) for Scroll Mode.
- **Persistence & desktop `.md` sync:** `ReviewNotesStore` persists notes to `SharedPreferences` (`widgetbook_review_notes_v1`) and, on `dart:io` desktop builds, auto-writes Markdown to `REVIEW_NOTES_MD_PATH` (`--dart-define=REVIEW_NOTES_MD_PATH=...`), `review_notes.md`, or `~/widgetbook_review_notes.md`.

## Usage

```dart
import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_review/widgetbook_review.dart';

final _reviewNotesStore = ReviewNotesStore();

final config = Config(
  components: components,
  appBuilder: materialAppBuilder,
  home: ScrollGalleryPage(
    components: components,
    store: _reviewNotesStore,
    lightTheme: ThemeData.light(),
    darkTheme: ThemeData.dark(),
  ),
  addons: [
    ReviewNotesAddon(store: _reviewNotesStore),
    ScrollModeAddon(),
    DualThemeAddon(
      lightTheme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
    ),
  ],
);
```

## Keyboard Shortcuts (Scroll Mode)

- `ArrowDown` / `ArrowUp`, `PageDown` / `PageUp`: Scroll gallery
- `J` / `N` and `K` / `P`: Step to next / previous story
- `A` / `F`: Mark active story **Approved** / **Needs Fix**

## Testing

```sh
cd mobile/packages/widgetbook_review
flutter test --no-pub
flutter analyze --no-pub
```
