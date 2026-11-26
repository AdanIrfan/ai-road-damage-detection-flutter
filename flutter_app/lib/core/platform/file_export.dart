import 'dart:typed_data';

import 'file_export_stub.dart' if (dart.library.js_interop) 'file_export_web.dart' if (dart.library.io) 'file_export_io.dart' as platform;

/// Hands a generated file (the analytics CSV) to the user: a direct download in the browser, the
/// system share sheet on Android/iOS (save to Files/Drive, send by email, ...).
Future<void> exportFile({required String fileName, required String mimeType, required Uint8List bytes}) =>
    platform.exportFile(fileName: fileName, mimeType: mimeType, bytes: bytes);
