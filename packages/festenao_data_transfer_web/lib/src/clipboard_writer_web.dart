import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:web/web.dart' as web;

/// Writes `navigator.clipboard`: a text, an image as a PNG (a
/// `ClipboardItem` whose image comes later, as Safari requires).
///
/// The browser writes only during a user action, the page focused: call
/// [writeImage] from the tap itself, the image still being read.
class DataTransferClipboardWriterWeb implements DataTransferClipboardWriter {
  /// The writer of `navigator.clipboard`.
  const DataTransferClipboardWriterWeb();

  static web.Clipboard get _clipboard => web.window.navigator.clipboard;

  /// Whether the page has `navigator.clipboard` (a secure context).
  static bool get _hasClipboard =>
      (web.window.navigator as JSObject).has('clipboard');

  @override
  Future<void> writeText(String text) async {
    if (!_hasClipboard) {
      throw UnsupportedError('No navigator.clipboard (not a secure context)');
    }
    await _clipboard.writeText(text).toDart;
  }

  /// True in a browser with `ClipboardItem` (Chrome, Edge, Safari, Firefox
  /// 127 or later), in a secure context.
  @override
  bool get canWriteImage => _hasClipboard && globalContext.has('ClipboardItem');

  @override
  Future<void> writeImage(Future<Uint8List> bytes) async {
    if (!canWriteImage) {
      throw UnsupportedError('No ClipboardItem in this browser');
    }
    var png = _pngBlob(bytes);
    // The item at once, its image later: the user action is kept.
    var items = JSObject()..setProperty('image/png'.toJS, png.toJS);
    try {
      await _clipboard.write([web.ClipboardItem(items)].toJS).toDart;
    } catch (e, st) {
      // The image failed (not an image, not read): that error, not the
      // browser's.
      await png;
      Error.throwWithStackTrace(e, st);
    }
  }
}

/// The image [bytes] as a PNG blob, unchanged when already a PNG.
Future<web.Blob> _pngBlob(Future<Uint8List> bytes) async {
  var data = await bytes;
  if (dataTransferMimeTypeFromBytes(data) == 'image/png') {
    return _blob(data, 'image/png');
  }
  return _canvasPng(data);
}

web.Blob _blob(Uint8List data, String type) =>
    web.Blob([data.toJS].toJS, web.BlobPropertyBag(type: type));

/// Decodes [data] (any image the browser reads) and encodes it as a PNG.
Future<web.Blob> _canvasPng(Uint8List data) async {
  var mimeType = dataTransferMimeTypeFromBytes(data);
  if (!dataTransferIsImageMimeType(mimeType)) {
    throw ArgumentError.value(mimeType, 'bytes', 'Not an image');
  }
  var bitmap = await web.window
      .createImageBitmap(_blob(data, mimeType!))
      .toDart;
  try {
    var canvas = web.HTMLCanvasElement()
      ..width = bitmap.width
      ..height = bitmap.height;
    (canvas.getContext('2d')! as web.CanvasRenderingContext2D).drawImage(
      bitmap,
      0,
      0,
    );
    var completer = Completer<web.Blob>();
    canvas.toBlob(
      (web.Blob? blob) {
        if (blob == null) {
          completer.completeError(StateError('PNG not encoded'));
        } else {
          completer.complete(blob);
        }
      }.toJS,
      'image/png',
    );
    return await completer.future;
  } finally {
    bitmap.close();
  }
}

/// The image [bytes] (any image the browser reads: PNG, JPEG, GIF, WebP)
/// as a PNG, the bytes given when already one; an [ArgumentError] when not
/// an image.
Future<Uint8List> dataTransferWebImageToPng(Uint8List bytes) async {
  if (dataTransferMimeTypeFromBytes(bytes) == 'image/png') {
    return bytes;
  }
  var blob = await _canvasPng(bytes);
  return (await blob.arrayBuffer().toDart).toDart.asUint8List();
}
