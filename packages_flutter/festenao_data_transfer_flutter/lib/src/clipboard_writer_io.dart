import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:path/path.dart';
import 'package:process_run/process_run.dart'
    show runExecutableArguments, whichSync;

/// The `sh` script writing the PNG file given as `$1` to the clipboard on
/// Linux: `wl-copy` under Wayland, else `xclip` under X11; null when
/// neither is there (pasteboard does not write images on Linux).
///
/// Both leave a process serving the clipboard: its output goes to
/// `/dev/null`, so that no pipe of ours keeps the run open.
String? linuxClipboardImageScript({
  required Map<String, String> environment,
  required String? Function(String command) which,
}) {
  if ((environment['WAYLAND_DISPLAY'] ?? '').isNotEmpty &&
      which('wl-copy') != null) {
    return r'exec wl-copy --type image/png < "$1" > /dev/null 2>&1';
  }
  if ((environment['DISPLAY'] ?? '').isNotEmpty && which('xclip') != null) {
    return r'exec xclip -selection clipboard -t image/png -i "$1" '
        '> /dev/null 2>&1';
  }
  return null;
}

final _linuxScript = Platform.isLinux
    ? linuxClipboardImageScript(
        environment: Platform.environment,
        which: whichSync,
      )
    : null;

/// Linux with `wl-copy` or `xclip`, Android, iOS, macOS, Windows.
bool platformCanWriteImage() =>
    Platform.isLinux ? _linuxScript != null : _pasteboardWritesImages;

bool get _pasteboardWritesImages =>
    Platform.isAndroid ||
    Platform.isIOS ||
    Platform.isMacOS ||
    Platform.isWindows;

/// The image as a PNG: pasteboard (Android, iOS, macOS, Windows), `wl-copy`
/// or `xclip` on Linux.
Future<void> platformWriteImage(Future<Uint8List> bytes) async {
  var png = await clipboardImagePng(await bytes);
  if (Platform.isLinux) {
    var script =
        _linuxScript ??
        (throw UnsupportedError('No wl-copy or xclip to copy an image'));
    var directory = await Directory.systemTemp.createTemp('clipboard_image');
    try {
      var path = join(directory.path, 'image.png');
      await File(path).writeAsBytes(png);
      var exitCode = await _runScriptInIsolate(script, path);
      if (exitCode != 0) {
        throw StateError('Image not copied (exit code $exitCode)');
      }
    } finally {
      await directory.delete(recursive: true);
    }
  } else if (_pasteboardWritesImages) {
    await Pasteboard.writeImage(png);
  } else {
    throw UnsupportedError('No image in the clipboard on this platform');
  }
}

/// Runs `sh -c [script] sh [path]` away from the UI isolate (starting a
/// process forks the whole app); the closure sees the two strings only.
Future<int> _runScriptInIsolate(String script, String path) => Isolate.run(
  () async =>
      (await runExecutableArguments('sh', ['-c', script, 'sh', path])).exitCode,
);

/// The image [bytes] as a PNG (decoded and encoded by Flutter), the bytes
/// given when already one; an [ArgumentError] when not an image.
Future<Uint8List> clipboardImagePng(Uint8List bytes) async {
  var mimeType = dataTransferMimeTypeFromBytes(bytes);
  if (mimeType == 'image/png') {
    return bytes;
  }
  if (!dataTransferIsImageMimeType(mimeType)) {
    throw ArgumentError.value(mimeType, 'bytes', 'Not an image');
  }
  var codec = await ui.instantiateImageCodec(bytes);
  try {
    var frame = await codec.getNextFrame();
    try {
      var data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('PNG not encoded');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
