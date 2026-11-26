import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A photo chosen or captured on the device, ready to upload. The backend detects the real type
/// from the file content; the name and type here only describe the part.
class PhotoUpload {
  const PhotoUpload({required this.bytes, required this.mimeType});

  final Uint8List bytes;

  /// "image/jpeg" or "image/png" (checked before upload; anything else is refused on the device).
  final String mimeType;

  bool get isPng => mimeType == 'image/png';

  MultipartFile toMultipart(String baseName) => MultipartFile.fromBytes(
        bytes,
        filename: isPng ? '$baseName.png' : '$baseName.jpg',
        contentType: DioMediaType('image', isPng ? 'png' : 'jpeg'),
      );
}

/// Limits the backend enforces; checked on the device only to give quicker feedback.
const maxPhotoBytes = 10 * 1024 * 1024;

/// Detects JPEG/PNG from the first bytes (the backend does the same, authoritatively).
String? detectImageMime(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return 'image/jpeg';
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  return null;
}
