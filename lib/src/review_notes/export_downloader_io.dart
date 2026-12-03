import 'dart:io';

Future<String> saveMarkdownExport(
  String filename,
  String content, {
  Directory? directory,
}) async {
  final targetDir = directory ?? Directory.current;
  final file = File('${targetDir.path}${Platform.pathSeparator}$filename');
  await file.writeAsString(content);
  return file.path;
}
