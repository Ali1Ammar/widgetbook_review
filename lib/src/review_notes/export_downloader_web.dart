import 'dart:js_interop';

@JS('document.createElement')
external _JSAnchorElement _createElement(String tagName);

@JS('document.body.appendChild')
external void _appendChild(_JSAnchorElement child);

@JS('document.body.removeChild')
external void _removeChild(_JSAnchorElement child);

extension type _JSAnchorElement(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

Future<String> saveMarkdownExport(
  String filename,
  String content, {
  Object? directory,
}) async {
  final encoded = Uri.encodeComponent(content);
  final anchor = _createElement('a')
    ..href = 'data:text/markdown;charset=utf-8,$encoded'
    ..download = filename;
  _appendChild(anchor);
  anchor.click();
  _removeChild(anchor);
  return 'Downloaded $filename';
}
