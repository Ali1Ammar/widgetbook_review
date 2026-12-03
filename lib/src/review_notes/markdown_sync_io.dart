import 'dart:io';

Future<String?> writeMarkdownNotesFile(
  String content, {
  String? filePathOverride,
}) async {
  if (Platform.environment.containsKey('FLUTTER_TEST') &&
      filePathOverride == null) {
    return null;
  }

  const envPath = String.fromEnvironment('REVIEW_NOTES_MD_PATH');
  final String targetPath;
  if (filePathOverride != null && filePathOverride.isNotEmpty) {
    targetPath = filePathOverride;
  } else if (envPath.isNotEmpty) {
    targetPath = envPath;
  } else if (Directory('lib/review_notes').existsSync()) {
    targetPath = 'review_notes.md';
  } else {
    final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
    targetPath = '$home${Platform.pathSeparator}widgetbook_review_notes.md';
  }

  try {
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
    return file.absolute.path;
  } on FileSystemException {
    return null;
  }
}
