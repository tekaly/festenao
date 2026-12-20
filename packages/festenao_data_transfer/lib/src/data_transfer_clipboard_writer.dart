import 'dart:typed_data';

/// Writes the clipboard of the platform: a text, or an image that pastes as
/// an image in another app (a chat, a document, an image editor).
///
/// The Flutter version (festenao_data_transfer_flutter) writes the
/// clipboard of the system, the web version (festenao_data_transfer_web)
/// `navigator.clipboard`; `DataTransferClipboardMemory` is the one of the
/// tests, a reader and a writer.
abstract class DataTransferClipboardWriter {
  /// Puts [text] in the clipboard.
  Future<void> writeText(String text);

  /// Whether [writeImage] can put an image in the clipboard here: false
  /// where the platform cannot (a browser without `ClipboardItem`, Linux
  /// without `wl-copy` or `xclip`), offer to save the image instead.
  bool get canWriteImage;

  /// Puts the image [bytes] in the clipboard, as a PNG image (any image the
  /// platform decodes: PNG, JPEG, GIF, WebP...).
  ///
  /// [bytes] is a future: when the user taps Copy, start reading the image
  /// and pass that read, unawaited. A browser writes the clipboard during a
  /// user action only: Safari keeps that action for a write started at
  /// once, whose content comes later, not for a write started after an
  /// await.
  ///
  /// Throws when the image is not written: the platform cannot (see
  /// [canWriteImage]), the browser or the user refused, the bytes are not
  /// an image, [bytes] failed.
  Future<void> writeImage(Future<Uint8List> bytes);
}
