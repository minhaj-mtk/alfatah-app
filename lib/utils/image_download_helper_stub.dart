import 'dart:typed_data';

Future<String> saveImageBytes({
  required Uint8List bytes,
  required String fileName,
  required String fallbackUrl,
}) async {
  throw UnsupportedError('Platform not supported for image download.');
}
