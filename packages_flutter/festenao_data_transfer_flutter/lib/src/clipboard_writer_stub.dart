import 'dart:typed_data';

/// No image in the clipboard here.
bool platformCanWriteImage() => false;

/// No image in the clipboard here.
Future<void> platformWriteImage(Future<Uint8List> bytes) async {
  await bytes;
  throw UnsupportedError('No image in the clipboard on this platform');
}
