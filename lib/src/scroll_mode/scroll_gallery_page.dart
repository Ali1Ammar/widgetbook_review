import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:widgetbook/widgetbook.dart';

import '../addons/scroll_mode_addon.dart';
import '../review_notes/review_note.dart';
import '../review_notes/review_notes_store.dart';
import 'widget_hit_inspector.dart';

class _StoryEntry {
  const _StoryEntry({
    required this.component,
    required this.story,
  });

  final Component component;
  final Story story;
}

class ScrollGalleryPage extends StatefulWidget {
  const ScrollGalleryPage({
    super.key,
    required this.components,
    required this.store,
    required this.lightTheme,
    required this.darkTheme,
    this.settingsOverride,
  });

  final List<Component> components;
  final ReviewNotesStore store;
  final ThemeData lightTheme;
  final ThemeData darkTheme;
  final ScrollModeSettings? settingsOverride;

  @override
  State<ScrollGalleryPage> createState() => _ScrollGalleryPageState();
}

class _ScrollGalleryPageState extends State<ScrollGalleryPage> {
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final Map<String, GlobalKey> _boundaryKeys = {};
  final Map<String, GlobalKey> _previewKeys = {};
  late final List<_StoryEntry> _allEntries;
  late final List<_StoryEntry> _screenEntries;
  late final List<_StoryEntry> _catalogEntries;
  late final Config _lightConfig;
  late final Config _darkConfig;

  Story? _selectedStory;

  @override
  void initState() {
    super.initState();
    if (!widget.store.isLoaded) {
      widget.store.load();
    }

    _allEntries = [
      for (final component in widget.components)
        for (final story in component.stories)
          _StoryEntry(component: component, story: story),
    ];
    _screenEntries = _allEntries
        .where((e) => e.component.fullPath.contains('screens'))
        .toList();
    _catalogEntries = _allEntries
        .where((e) => !e.component.fullPath.contains('screens'))
        .toList();

    _lightConfig = _buildPreviewConfig('Light', widget.lightTheme);
    _darkConfig = _buildPreviewConfig('Dark', widget.darkTheme);
  }

  Config _buildPreviewConfig(String name, ThemeData theme) {
    return Config(
      appBuilder: (context, child) => Material(
        type: MaterialType.transparency,
        child: child,
      ),
      addons: [
        MaterialThemeAddon({name: theme}),
      ],
    );
  }

  @override
  void dispose() {
    if (kIsWeb) {
      BrowserContextMenu.enableContextMenu();
    }
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ScrollModeSettings _readSettings(BuildContext context) {
    if (widget.settingsOverride != null) return widget.settingsOverride!;
    final state = WidgetbookState.maybeOf(context);
    if (state == null) {
      return ScrollModeSettings(
        filter: _screenEntries.isEmpty
            ? ScrollGalleryFilter.all
            : ScrollGalleryFilter.screens,
      );
    }
    final addon = state.config.addons
        ?.whereType<ScrollModeAddon>()
        .firstOrNull;
    if (addon == null) return const ScrollModeSettings();
    return addon.valueFromQueryGroup(state.queryGroups[addon.groupName]);
  }

  ({double width, double height, double textScale}) _readDeviceAddons(
    BuildContext context,
  ) {
    final state = WidgetbookState.maybeOf(context);
    if (state == null) {
      return (width: 390.0, height: 844.0, textScale: 1.0);
    }

    var width = 390.0;
    var height = 844.0;
    var textScale = 1.0;

    for (final addon in state.config.addons ?? const <Addon>[]) {
      if (addon is ViewportAddon) {
        final viewport = addon.valueFromQueryGroup(
          state.queryGroups[addon.groupName],
        );
        if (viewport.maxWidth.isFinite && viewport.maxWidth > 0) {
          width = viewport.maxWidth;
        }
        if (viewport.maxHeight.isFinite && viewport.maxHeight > 0) {
          height = viewport.maxHeight;
        }
      } else if (addon is TextScaleAddon) {
        textScale = addon.valueFromQueryGroup(
          state.queryGroups[addon.groupName],
        );
      }
    }

    return (width: width, height: height, textScale: textScale);
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final target = (position.pixels + delta)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    _scrollController.jumpTo(target);
  }

  List<_StoryEntry> _visibleEntries(ScrollModeSettings settings) {
    final base = switch (settings.filter) {
      ScrollGalleryFilter.screens =>
        _screenEntries.isEmpty ? _allEntries : _screenEntries,
      ScrollGalleryFilter.catalog => _catalogEntries,
      ScrollGalleryFilter.all => _allEntries,
    };

    return switch (settings.statusFilter) {
      ScrollStatusFilter.all => base,
      ScrollStatusFilter.needsFix => base
          .where((e) =>
              widget.store.noteFor(e.story.path)?.status ==
              ReviewStatus.needsFix)
          .toList(),
      ScrollStatusFilter.unreviewed => base
          .where((e) => widget.store.noteFor(e.story.path) == null)
          .toList(),
    };
  }

  Future<void> _setStatus(
    Story story,
    ReviewStatus status,
    double viewportWidth,
    double textScale,
  ) async {
    await widget.store.load();
    final existing = widget.store.noteFor(story.path);
    await widget.store.upsert(
      ReviewNote(
        storyKey: story.path,
        componentName: story.component.name,
        storyName: story.name,
        severity: existing?.severity ?? ReviewSeverity.issue,
        status: status,
        pins: existing?.pins ?? const [],
        modeSummary: 'Light & Dark · ${viewportWidth.round()}px'
            '${textScale != 1.0 ? ' · ${textScale}x' : ''}',
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    if (status == ReviewStatus.needsFix) {
      await _captureScreenshot(story.path);
    }
    _focusNode.requestFocus();
  }

  Future<void> _addPinWithNote(
    Story story,
    String themeLabel,
    Offset localPosition,
    Offset globalPosition,
    double width,
    double height,
    double viewportWidth,
    double textScale, {
    WidgetHitInfo? hitInfo,
  }) async {
    await widget.store.load();
    if (!mounted) return;
    setState(() => _selectedStory = story);
    final x = (localPosition.dx / width).clamp(0.0, 1.0);
    final y = (localPosition.dy / height).clamp(0.0, 1.0);
    final existing = widget.store.noteFor(story.path);
    final pinNumber = (existing?.pins.length ?? 0) + 1;
    final badgeLabel =
        '#$pinNumber · $themeLabel · ${(x * 100).round()}%, ${(y * 100).round()}%';

    final result = await _showAnchoredPinComposer(
      anchor: globalPosition,
      pinNumber: pinNumber,
      badgeLabel: badgeLabel,
      targetLabel: hitInfo?.shortLabel,
      initialText: '',
      showAnchorPin: true,
    );
    if (result == null) {
      _focusNode.requestFocus();
      return;
    }

    final latest = widget.store.noteFor(story.path);
    final pin = ReviewPin(
      x: x,
      y: y,
      themeLabel: themeLabel,
      note: result.note,
      target: hitInfo?.targetSummary ?? '',
    );
    final nextStatus = latest?.status ?? ReviewStatus.needsFix;
    await widget.store.upsert(
      ReviewNote(
        storyKey: story.path,
        componentName: story.component.name,
        storyName: story.name,
        severity: latest?.severity ?? ReviewSeverity.issue,
        status: nextStatus,
        pins: [...(latest?.pins ?? const []), pin],
        modeSummary: 'Light & Dark · ${viewportWidth.round()}px'
            '${textScale != 1.0 ? ' · ${textScale}x' : ''}',
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    if (nextStatus == ReviewStatus.needsFix) {
      await _captureScreenshot(story.path);
    }
    _focusNode.requestFocus();
  }

  Future<void> _editPin(
    Story story,
    int pinIndex,
    Offset globalPosition,
    double viewportWidth,
    double textScale,
  ) async {
    final existing = widget.store.noteFor(story.path);
    if (existing == null || pinIndex < 0 || pinIndex >= existing.pins.length) {
      return;
    }
    setState(() => _selectedStory = story);
    final pin = existing.pins[pinIndex];
    final badgeLabel =
        '#${pinIndex + 1} · ${pin.themeLabel} · ${(pin.x * 100).round()}%, ${(pin.y * 100).round()}%';

    final result = await _showAnchoredPinComposer(
      anchor: globalPosition,
      pinNumber: pinIndex + 1,
      badgeLabel: badgeLabel,
      targetLabel: pin.target.isNotEmpty ? pin.target : null,
      initialText: pin.note,
      allowDelete: true,
    );
    if (result == null) {
      _focusNode.requestFocus();
      return;
    }

    final updatedPins = [...existing.pins];
    if (result.deleted) {
      updatedPins.removeAt(pinIndex);
    } else {
      updatedPins[pinIndex] = pin.copyWith(note: result.note);
    }
    await widget.store.upsert(
      existing.copyWith(
        pins: updatedPins,
        modeSummary: 'Light & Dark · ${viewportWidth.round()}px'
            '${textScale != 1.0 ? ' · ${textScale}x' : ''}',
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    if (!result.deleted && existing.status == ReviewStatus.needsFix) {
      await _captureScreenshot(story.path);
    }
    _focusNode.requestFocus();
  }

  Future<void> _captureScreenshot(String storyPath) async {
    final key = _boundaryKeys[storyPath];
    final boundary = key?.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    try {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null) {
        widget.store.setScreenshot(storyPath, data.buffer.asUint8List());
      }
    } catch (_) {
      // Ignore capture errors in headless environments.
    }
  }

  void _stepSelection(int delta, List<_StoryEntry> entries) {
    if (entries.isEmpty) return;
    final currentIndex =
        entries.indexWhere((e) => e.story == _selectedStory);
    final nextIndex = currentIndex == -1
        ? 0
        : (currentIndex + delta).clamp(0, entries.length - 1);
    setState(() => _selectedStory = entries[nextIndex].story);
    _scrollBy(delta * _lastItemExtent);
  }

  void _scrollToStory(String storyKey, List<_StoryEntry> entries) {
    final index = entries.indexWhere((e) => e.story.path == storyKey);
    if (index == -1) return;
    setState(() => _selectedStory = entries[index].story);
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final target = (index * _lastItemExtent)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    _scrollController.jumpTo(target);
  }

  double _lastItemExtent = 604.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final settings = _readSettings(context);
        final device = _readDeviceAddons(context);
        final entries = _visibleEntries(settings);
        final activeStory = _selectedStory ??
            (entries.isNotEmpty ? entries.first.story : null);
        final pendingScrollKey = widget.store.consumePendingScrollStoryKey();
        if (pendingScrollKey != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _scrollToStory(pendingScrollKey, entries);
          });
        }

        return Material(
          color: Theme.of(context).colorScheme.surface,
          child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    _scrollBy(280),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    _scrollBy(-280),
                const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                    _scrollBy(600),
                const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                    _scrollBy(-600),
                const SingleActivator(LogicalKeyboardKey.keyJ): () =>
                    _stepSelection(1, entries),
                const SingleActivator(LogicalKeyboardKey.keyN): () =>
                    _stepSelection(1, entries),
                const SingleActivator(LogicalKeyboardKey.keyK): () =>
                    _stepSelection(-1, entries),
                const SingleActivator(LogicalKeyboardKey.keyP): () =>
                    _stepSelection(-1, entries),
                const SingleActivator(LogicalKeyboardKey.keyA): () {
                  if (activeStory != null) {
                    _setStatus(
                      activeStory,
                      ReviewStatus.approved,
                      device.width,
                      device.textScale,
                    );
                  }
                },
                const SingleActivator(LogicalKeyboardKey.keyF): () {
                  if (activeStory != null) {
                    _setStatus(
                      activeStory,
                      ReviewStatus.needsFix,
                      device.width,
                      device.textScale,
                    );
                  }
                },
              },
              child: Focus(
                focusNode: _focusNode,
                autofocus: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: entries.isEmpty
                          ? const Center(
                              child: Text('No stories in this filter.'),
                            )
                          : Localizations.override(
                              context: context,
                              locale: const Locale('ar'),
                              delegates: GlobalMaterialLocalizations.delegates,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    // Focus 85% of viewport height on the active
                                    // story while peeking 15% of the next item.
                                    final itemExtent =
                                        (constraints.maxHeight * 0.85)
                                            .clamp(420.0, 1200.0);
                                    _lastItemExtent = itemExtent;
                                    final displayHeight =
                                        (itemExtent - 84.0).clamp(320.0, 1100.0);
                                    return Scrollbar(
                                      controller: _scrollController,
                                      thumbVisibility: true,
                                      interactive: true,
                                      child: ListView.builder(
                                        controller: _scrollController,
                                        itemExtent: itemExtent,
                                        padding: const EdgeInsets.all(16),
                                        itemCount: entries.length,
                                        itemBuilder: (context, index) =>
                                            _buildStoryCard(
                                          context,
                                          entries[index],
                                          index,
                                          settings,
                                          device,
                                          displayHeight,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
        );
      },
    );
  }

  Widget _buildStoryCard(
    BuildContext context,
    _StoryEntry entry,
    int index,
    ScrollModeSettings settings,
    ({double width, double height, double textScale}) device,
    double displayHeight,
  ) {
    final isSelected = _selectedStory == entry.story;
    final note = widget.store.noteFor(entry.story.path);
    final status = note?.status ?? ReviewStatus.unreviewed;
    final pins = note?.pins ?? const <ReviewPin>[];
    final boundaryKey = _boundaryKeys.putIfAbsent(
      entry.story.path,
      GlobalKey.new,
    );

    final borderColor = switch (status) {
      ReviewStatus.approved => Colors.green,
      ReviewStatus.needsFix => Colors.orange,
      ReviewStatus.resolved => Colors.blue,
      ReviewStatus.unreviewed => isSelected
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).dividerColor,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: borderColor,
          width: isSelected || status != ReviewStatus.unreviewed ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 188,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      entry.story.path,
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: Key('scroll_card_approve_$index'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.centerLeft,
                        foregroundColor: status == ReviewStatus.approved
                            ? Colors.green
                            : null,
                      ),
                      onPressed: () => _setStatus(
                        entry.story,
                        ReviewStatus.approved,
                        device.width,
                        device.textScale,
                      ),
                      icon: const Icon(Icons.check, size: 15),
                      label: const Text('Approve'),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      key: Key('scroll_card_needs_fix_$index'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.centerLeft,
                        foregroundColor: status == ReviewStatus.needsFix
                            ? Colors.orange
                            : null,
                      ),
                      onPressed: () => _setStatus(
                        entry.story,
                        ReviewStatus.needsFix,
                        device.width,
                        device.textScale,
                      ),
                      icon: const Icon(Icons.flag_outlined, size: 15),
                      label: const Text('Needs Fix'),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () {
                        WidgetbookState.maybeOf(context)?.goToStory(entry.story);
                      },
                      icon: const Icon(Icons.open_in_new, size: 15),
                      label: const Text('Open'),
                    ),
                    if (pins.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: pins.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 6),
                          itemBuilder: (context, i) {
                            final pin = pins[i];
                            final pinNote = pin.note.trim();
                            final theme = Theme.of(context);
                            return Material(
                              color: theme.colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(8),
                              child: GestureDetector(
                                key: Key('sidebar_pin_${index}_$i'),
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (details) => _editPin(
                                  entry.story,
                                  i,
                                  details.globalPosition,
                                  device.width,
                                  device.textScale,
                                ),
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '#${i + 1}'
                                          '${pin.themeLabel.isNotEmpty ? ' · ${pin.themeLabel}' : ''}'
                                          ' · ${(pin.x * 100).round()}%, ${(pin.y * 100).round()}%',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (pin.target.trim().isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            pin.target.trim(),
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              color: theme.colorScheme.primary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                        if (pinNote.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            pinNote,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              _buildPreviewFrame(
                context,
                story: entry.story,
                label: 'Light',
                pins: pins,
                settings: settings,
                device: device,
                displayHeight: displayHeight,
                boundaryKey: boundaryKey,
                child: entry.story.buildWithConfig(context, _lightConfig),
              ),
              const SizedBox(width: 24),
              _buildPreviewFrame(
                context,
                story: entry.story,
                label: 'Dark',
                pins: pins,
                settings: settings,
                device: device,
                displayHeight: displayHeight,
                child: entry.story.buildWithConfig(context, _darkConfig),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewFrame(
    BuildContext context, {
    required Story story,
    required String label,
    required List<ReviewPin> pins,
    required ScrollModeSettings settings,
    required ({double width, double height, double textScale}) device,
    required double displayHeight,
    GlobalKey? boundaryKey,
    required Widget child,
  }) {
    final displayWidth =
        (displayHeight * (device.width / device.height)).clamp(200.0, 520.0);
    final themedPins = [
      for (var i = 0; i < pins.length; i++)
        if (pins[i].themeLabel == label)
          (listIndex: i, index: i + 1, pin: pins[i]),
    ];

    final previewKey = _previewKeys.putIfAbsent(
      '${story.path}::$label',
      GlobalKey.new,
    );

    Widget content = Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox(
        width: device.width,
        height: device.height,
        child: IgnorePointer(
          child: SizedBox.expand(
            key: previewKey,
            child: child,
          ),
        ),
      ),
    );
    if (device.textScale != 1.0) {
      content = MediaQuery.withClampedTextScaling(
        minScaleFactor: device.textScale,
        maxScaleFactor: device.textScale,
        child: content,
      );
    }

    Widget frame = Container(
      key: const Key('scroll_preview_frame'),
      width: displayWidth,
      height: displayHeight,
      decoration: BoxDecoration(
        border: Border.all(
          color: Theme.of(context).dividerColor,
          width: 1,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            key: boundaryKey,
            child: FittedBox(
              fit: BoxFit.contain,
              child: content,
            ),
          ),
          for (final item in themedPins)
            Positioned(
              left: (item.pin.x * displayWidth - 11)
                  .clamp(0.0, displayWidth - 22),
              top: (item.pin.y * displayHeight - 11)
                  .clamp(0.0, displayHeight - 22),
              child: Tooltip(
                message: _pinTooltipMessage(item.index, item.pin),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: Key('pin_badge_${item.listIndex}'),
                    onTapDown: (details) => _editPin(
                      story,
                      item.listIndex,
                      details.globalPosition,
                      device.width,
                      device.textScale,
                    ),
                    child: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '${item.index}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    frame = GestureDetector(
      onSecondaryTapDown: (details) {
        final hitInfo = inspectWidgetAtPoint(
          previewKey.currentContext,
          details.globalPosition,
        );
        _addPinWithNote(
          story,
          label,
          details.localPosition,
          details.globalPosition,
          displayWidth,
          displayHeight,
          device.width,
          device.textScale,
          hitInfo: hitInfo,
        );
      },
      child: MouseRegion(
        onEnter:
            kIsWeb ? (_) => BrowserContextMenu.disableContextMenu() : null,
        onExit:
            kIsWeb ? (_) => BrowserContextMenu.enableContextMenu() : null,
        child: frame,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        frame,
      ],
    );
  }

  Future<_QuickNoteResult?> _showAnchoredPinComposer({
    required Offset anchor,
    required int pinNumber,
    required String badgeLabel,
    String? targetLabel,
    required String initialText,
    bool showAnchorPin = false,
    bool allowDelete = false,
  }) {
    return showGeneralDialog<_QuickNoteResult>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (_, _, _) {
        return _AnchoredPinOverlay(
          anchor: anchor,
          pinNumber: pinNumber,
          badgeLabel: badgeLabel,
          targetLabel: targetLabel,
          initialText: initialText,
          showAnchorPin: showAnchorPin,
          allowDelete: allowDelete,
        );
      },
      transitionBuilder: (context, animation, _, child) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOut,
          ),
          child: child,
        );
      },
    );
  }

  String _pinTooltipMessage(int index, ReviewPin pin) {
    final coords = '${(pin.x * 100).round()}%, ${(pin.y * 100).round()}%';
    final theme = pin.themeLabel.isNotEmpty ? '${pin.themeLabel}, ' : '';
    final target = pin.target.trim();
    final note = pin.note.trim();
    final lines = <String>[
      '#$index ($theme$coords)',
      if (target.isNotEmpty) target,
      if (note.isNotEmpty) note,
    ];
    return lines.join('\n');
  }
}

class _QuickNoteResult {
  const _QuickNoteResult({this.note = '', this.deleted = false});

  final String note;
  final bool deleted;
}

class _AnchoredPinOverlay extends StatefulWidget {
  const _AnchoredPinOverlay({
    required this.anchor,
    required this.pinNumber,
    required this.badgeLabel,
    this.targetLabel,
    required this.initialText,
    required this.showAnchorPin,
    required this.allowDelete,
  });

  final Offset anchor;
  final int pinNumber;
  final String badgeLabel;
  final String? targetLabel;
  final String initialText;
  final bool showAnchorPin;
  final bool allowDelete;

  @override
  State<_AnchoredPinOverlay> createState() => _AnchoredPinOverlayState();
}

class _AnchoredPinOverlayState extends State<_AnchoredPinOverlay> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(_QuickNoteResult(note: _controller.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    const cardWidth = 280.0;
    const estimatedCardHeight = 190.0;
    const edgePadding = 12.0;

    final theme = Theme.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final usableHeight =
        (screenSize.height - viewInsets.bottom).clamp(160.0, screenSize.height);

    final fitsRight =
        widget.anchor.dx + 16 + cardWidth <= screenSize.width - edgePadding;
    final rawLeft =
        fitsRight ? widget.anchor.dx + 16 : widget.anchor.dx - 16 - cardWidth;
    final left = rawLeft.clamp(
      edgePadding,
      (screenSize.width - cardWidth - edgePadding).clamp(
        edgePadding,
        screenSize.width,
      ),
    );
    final top = (widget.anchor.dy - 20).clamp(
      edgePadding,
      (usableHeight - estimatedCardHeight - edgePadding).clamp(
        edgePadding,
        usableHeight,
      ),
    );

    return Stack(
      children: [
        if (widget.showAnchorPin)
          Positioned(
            left: (widget.anchor.dx - 11).clamp(0.0, screenSize.width - 22),
            top: (widget.anchor.dy - 11).clamp(0.0, screenSize.height - 22),
            child: IgnorePointer(
              child: Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.error,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  '${widget.pinNumber}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: left,
          top: top,
          child: SizedBox(
            width: cardWidth,
            child: Material(
              elevation: 10,
              color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                widget.badgeLabel,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onErrorContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                        if (widget.allowDelete)
                          IconButton(
                            key: const Key('pin_note_delete'),
                            icon: const Icon(Icons.delete_outline, size: 16),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 28,
                              height: 28,
                            ),
                            color: theme.colorScheme.error,
                            tooltip: 'Delete pin',
                            onPressed: () => Navigator.of(context).pop(
                              const _QuickNoteResult(deleted: true),
                            ),
                          ),
                        IconButton(
                          key: const Key('quick_note_cancel'),
                          icon: const Icon(Icons.close, size: 16),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 28,
                            height: 28,
                          ),
                          tooltip: 'Cancel',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    if (widget.targetLabel != null &&
                        widget.targetLabel!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          key: const Key('pin_target_chip'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            widget.targetLabel!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('quick_note_field'),
                      controller: _controller,
                      autofocus: true,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      style: theme.textTheme.bodyMedium,
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          'Esc to cancel',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const Spacer(),
                        FilledButton(
                          key: const Key('quick_note_save'),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          onPressed: _save,
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
