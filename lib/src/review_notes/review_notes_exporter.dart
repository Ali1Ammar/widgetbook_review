import 'dart:convert';
import 'dart:typed_data';

import 'review_note.dart';

String _formatTimestamp(DateTime? now) {
  final timestamp = (now ?? DateTime.now()).toUtc();
  return '${timestamp.year.toString().padLeft(4, '0')}-'
      '${timestamp.month.toString().padLeft(2, '0')}-'
      '${timestamp.day.toString().padLeft(2, '0')} '
      '${timestamp.hour.toString().padLeft(2, '0')}:'
      '${timestamp.minute.toString().padLeft(2, '0')}';
}

String exportReviewNotesMarkdown(List<ReviewNote> notes, {DateTime? now}) {
  final formattedDate = _formatTimestamp(now);
  final sorted = [...notes]..sort((a, b) => a.storyKey.compareTo(b.storyKey));

  final buffer = StringBuffer()
    ..writeln('# Widgetbook Review Notes')
    ..writeln('Exported: $formattedDate')
    ..writeln();

  if (sorted.isEmpty) {
    buffer.writeln('_No notes recorded._');
    return buffer.toString();
  }

  for (final item in sorted) {
    buffer.writeln('## ${item.storyKey}');
    buffer.writeln('- **Status:** ${item.status.name}');
    buffer.writeln('- **Severity:** ${item.severity.name}');
    if (item.modeSummary.trim().isNotEmpty) {
      buffer.writeln('- **Context:** ${item.modeSummary}');
    }
    if (item.pins.isNotEmpty) {
      final pinText = [
        for (var i = 0; i < item.pins.length; i++) _formatPinMarkdown(i, item.pins[i]),
      ].join(', ');
      buffer.writeln('- **Pins:** $pinText');
    }
    buffer.writeln();
  }

  return buffer.toString();
}

String _formatPinMarkdown(int index, ReviewPin pin) {
  final theme = pin.themeLabel.isNotEmpty ? ' ${pin.themeLabel}' : '';
  final coords = '(${(pin.x * 100).round()}%, ${(pin.y * 100).round()}%)';
  final target = pin.target.trim().isNotEmpty ? ' [${pin.target.trim()}]' : '';
  final note = pin.note.trim();
  return note.isNotEmpty
      ? '#${index + 1}$theme $coords$target: $note'
      : '#${index + 1}$theme $coords$target';
}

String exportReviewNotesJson(
  List<ReviewNote> notes, {
  Map<String, Uint8List> screenshots = const {},
  DateTime? now,
}) {
  final sorted = [...notes]..sort((a, b) => a.storyKey.compareTo(b.storyKey));
  final payload = {
    'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'notes': [
      for (final item in sorted)
        {
          ...item.toJson(),
          if (screenshots[item.storyKey] != null)
            'screenshotBase64': base64Encode(screenshots[item.storyKey]!),
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}
