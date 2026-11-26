import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Same as the React app: a Blob, a temporary object URL and a clicked download link.
Future<void> exportFile({required String fileName, required String mimeType, required Uint8List bytes}) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType));
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(link);
  link.click();
  link.remove();
  web.URL.revokeObjectURL(url);
}
