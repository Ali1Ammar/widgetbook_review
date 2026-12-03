import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:widgetbook/widgetbook.dart';

import '../review_notes/export_downloader.dart';
import '../review_notes/review_note.dart';
import '../review_notes/review_notes_exporter.dart';
import '../review_notes/review_notes_store.dart';

class ReviewNotesAddon extends Addon<bool> {
  ReviewNotesAddon({
    required this.store,
    super.initialValue = true,
  }) : super(name: 'Review notes');

  final ReviewNotesStore store;

  late final _enabledField = BooleanField(
    name: 'enabled',
    initialValue: initialValue,
  );

  @override
  List<Field> get fields => [_enabledField];

  @override
  bool valueFromQueryGroup(QueryGroup? group) =>
      _enabledField.valueFrom(group);

  @override
  QueryGroup valueToQueryGroup(bool value) =>
      QueryGroup({_enabledField.name: _enabledField.toParam(value)});

  @override
  Widget buildFields(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: _ReviewNotesAddonPanel(
        name: name,
        store: store,
      ),
    );
  }

  @override
  Widget apply(BuildContext context, Widget child, bool setting) {
    if (!store.isLoaded) {
      store.load();
    }

    final state = WidgetbookState.maybeOf(context);
    if (state == null ||
        state.previewMode ||
        (state.story == null && state.scenario == null)) {
      return child;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          right: 16,
          bottom: 16,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: _buildBackToScrollPill(context, state),
          ),
        ),
      ],
    );
  }

  Widget _buildBackToScrollPill(BuildContext context, WidgetbookState state) {
    return Material(
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      color: Theme.of(context).colorScheme.surface,
      child: InkWell(
        key: const Key('back_to_scroll_mode_pill'),
        borderRadius: BorderRadius.circular(12),
        // ignore: invalid_use_of_internal_member
        onTap: () => state.updatePath(''),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.view_agenda_outlined, size: 18),
              SizedBox(width: 6),
              Text('Scroll Mode'),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewNotesAddonPanel extends StatefulWidget {
  const _ReviewNotesAddonPanel({
    required this.name,
    required this.store,
  });

  final String name;
  final ReviewNotesStore store;

  @override
  State<_ReviewNotesAddonPanel> createState() => _ReviewNotesAddonPanelState();
}

class _ReviewNotesAddonPanelState extends State<_ReviewNotesAddonPanel> {
  bool _confirmingClear = false;
  String? _statusMessage;

  Future<void> _copyMarkdown() async {
    final md = exportReviewNotesMarkdown(widget.store.allNotes);
    await Clipboard.setData(ClipboardData(text: md));
    if (mounted) {
      setState(() => _statusMessage = 'Copied Markdown');
    }
  }

  Future<void> _copyJson() async {
    final jsonStr = exportReviewNotesJson(
      widget.store.allNotes,
      screenshots: widget.store.screenshots,
    );
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      setState(() => _statusMessage = 'Copied JSON');
    }
  }

  Future<void> _downloadMarkdown() async {
    final md = exportReviewNotesMarkdown(widget.store.allNotes);
    final result = await saveMarkdownExport('widgetbook-notes.md', md);
    if (mounted) {
      setState(() => _statusMessage = result);
    }
  }

  Future<void> _confirmClearAll() async {
    await widget.store.clearAll();
    if (mounted) {
      setState(() {
        _confirmingClear = false;
        _statusMessage = 'Cleared all notes';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final notes = widget.store.allNotes;
        final storyCount = notes.length;
        final pinCount = notes.fold<int>(0, (sum, n) => sum + n.pins.length);
        final syncedPath = widget.store.markdownFilePath;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$pinCount ${pinCount == 1 ? 'pin' : 'pins'} · '
              '$storyCount ${storyCount == 1 ? 'screen' : 'screens'}',
              key: const Key('review_notes_summary'),
              style: theme.textTheme.bodyMedium,
            ),
            if (syncedPath != null && syncedPath.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Synced: $syncedPath',
                key: const Key('review_notes_synced_path'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('review_notes_copy_md'),
                  onPressed: _copyMarkdown,
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('Copy Markdown'),
                ),
                OutlinedButton.icon(
                  key: const Key('review_notes_copy_json'),
                  onPressed: _copyJson,
                  icon: const Icon(Icons.data_object, size: 16),
                  label: const Text('Copy JSON'),
                ),
                OutlinedButton.icon(
                  key: const Key('review_notes_download_md'),
                  onPressed: _downloadMarkdown,
                  icon: const Icon(Icons.download_outlined, size: 16),
                  label: const Text('Download Markdown'),
                ),
                if (!_confirmingClear)
                  TextButton.icon(
                    key: const Key('review_notes_clear_all'),
                    onPressed: notes.isEmpty
                        ? null
                        : () => setState(() => _confirmingClear = true),
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Clear All'),
                  ),
              ],
            ),
            if (_confirmingClear) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Clear all notes?',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  FilledButton(
                    key: const Key('review_notes_confirm_clear'),
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _confirmClearAll,
                    child: const Text('Confirm'),
                  ),
                  TextButton(
                    key: const Key('review_notes_cancel_clear'),
                    onPressed: () => setState(() => _confirmingClear = false),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _statusMessage!,
                key: const Key('review_notes_status'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (notes.isEmpty)
              Text(
                'No notes yet. Right-click a preview in Scroll Mode to add one.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: notes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) => _buildNoteTile(
                    context,
                    notes[index],
                    index,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildNoteTile(BuildContext context, ReviewNote note, int index) {
    final theme = Theme.of(context);
    final statusColor = switch (note.status) {
      ReviewStatus.approved => Colors.green,
      ReviewStatus.needsFix => Colors.orange,
      ReviewStatus.resolved => Colors.blue,
      ReviewStatus.unreviewed => theme.colorScheme.onSurfaceVariant,
    };
    final subtitleParts = <String>[
      for (var i = 0; i < note.pins.length; i++)
        '#${i + 1} ${note.pins[i].themeLabel}'
            ' (${(note.pins[i].x * 100).round()}%, ${(note.pins[i].y * 100).round()}%)'
            '${note.pins[i].target.trim().isNotEmpty ? ' [${note.pins[i].target.trim()}]' : ''}'
            '${note.pins[i].note.trim().isNotEmpty ? ': ${note.pins[i].note.trim()}' : ''}',
    ];

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: Key('review_note_item_$index'),
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          widget.store.requestScrollToStory(note.storyKey);
          final state = WidgetbookState.maybeOf(context);
          if (state != null &&
              (state.story != null || state.scenario != null)) {
            // ignore: invalid_use_of_internal_member
            state.updatePath('');
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            note.storyKey,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          note.status.name,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitleParts.join('\n'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                key: Key('review_note_delete_$index'),
                icon: const Icon(Icons.delete_outline, size: 16),
                tooltip: 'Delete note',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: () => widget.store.remove(note.storyKey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
