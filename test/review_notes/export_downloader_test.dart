import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:widgetbook_review/widgetbook_review.dart';

void main() {
  test('saveMarkdownExport writes markdown file to target directory on IO', () async {
    final tempDir = await Directory.systemTemp.createTemp('wb_export_test_');
    addTearDown(() => tempDir.delete(recursive: true));

    final result = await saveMarkdownExport(
      'widgetbook-notes.md',
      '# Notes\n- Fix me',
      directory: tempDir,
    );

    final expectedFile =
        File('${tempDir.path}${Platform.pathSeparator}widgetbook-notes.md');
    expect(result, expectedFile.path);
    expect(await expectedFile.readAsString(), '# Notes\n- Fix me');
  });
}
