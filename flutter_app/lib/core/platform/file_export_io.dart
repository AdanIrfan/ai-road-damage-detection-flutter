import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Android/iOS: the system share sheet, from which the file can be saved or sent.
Future<void> exportFile({required String fileName, required String mimeType, required Uint8List bytes}) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType, name: fileName)],
      fileNameOverrides: [fileName],
      subject: fileName,
    ),
  );
}
