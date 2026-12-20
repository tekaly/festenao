import 'dart:async';

import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pasteboard/pasteboard.dart';

import 'clipboard_writer_stub.dart'
    if (dart.library.js_interop) 'clipboard_writer_web.dart'
    if (dart.library.io) 'clipboard_writer_io.dart';
import 'data_transfer_xfile.dart';

/// Reads the parts of the clipboard, each read may fail (no clipboard in a
/// test, a part the platform does not have): pasteboard's and Flutter's by
/// default.
class DataTransferClipboardReaders {
  /// The readers, pasteboard's and Flutter's for the ones not given.
  const DataTransferClipboardReaders({
    this.image = _pasteboardImage,
    this.files = _pasteboardFiles,
    this.text = _flutterText,
  });

  /// The bytes of an image copied (PNG on most platforms), null when none.
  final Future<Uint8List?> Function() image;

  /// The paths (or `file://` uris) of the files copied in a file manager.
  final Future<List<String>> Function() files;

  /// The text copied.
  final Future<String?> Function() text;
}

Future<Uint8List?> _pasteboardImage() => Pasteboard.image;

Future<List<String>> _pasteboardFiles() => Pasteboard.files();

Future<String?> _flutterText() async =>
    (await Clipboard.getData(Clipboard.kTextPlain))?.text;

/// Writes the parts of the clipboard: Flutter's text, the image of the
/// platform by default (pasteboard on Android, iOS, macOS and Windows;
/// `wl-copy` or `xclip` on Linux; `navigator.clipboard` on the web).
class DataTransferClipboardWriters {
  /// The writers, the platform's for the ones not given.
  const DataTransferClipboardWriters({
    this.text = _flutterWriteText,
    this.image = platformWriteImage,
    this.canWriteImage = platformCanWriteImage,
  });

  /// Writes a text.
  final Future<void> Function(String text) text;

  /// Writes an image, as a PNG (see
  /// [DataTransferClipboardWriter.writeImage]).
  final Future<void> Function(Future<Uint8List> bytes) image;

  /// Whether [image] can write here.
  final bool Function() canWriteImage;
}

Future<void> _flutterWriteText(String text) =>
    Clipboard.setData(ClipboardData(text: text));

Future<T?> _tryRead<T>(Future<T> Function() read) async {
  try {
    return await read();
  } catch (_) {
    // Nothing of this kind, or no clipboard (a test).
    return null;
  }
}

/// The clipboard of the system in Flutter: an image copied (pasteboard), the
/// files copied in a file manager (pasteboard: Linux, macOS, Windows), text
/// (Flutter's `Clipboard`).
///
/// [onPaste] follows Ctrl+V (Cmd+V on macOS too) through Flutter's
/// `HardwareKeyboard` while the focus is not in a text field: register it
/// once, high in the app, and call [dispose] when done. In a browser,
/// reading an image asks the user first (`navigator.clipboard`), and copied
/// files are not readable.
///
/// Written, it puts a text (Flutter's `Clipboard`) or an image as a PNG
/// (see [DataTransferClipboardWriters]): a copy needs no [dispose].
class DataTransferClipboardFlutter
    implements DataTransferClipboard, DataTransferClipboardWriter {
  /// Creates the clipboard; [readers] and [writers] replace the platform
  /// in tests.
  DataTransferClipboardFlutter({
    this.readers = const DataTransferClipboardReaders(),
    this.writers = const DataTransferClipboardWriters(),
  });

  /// The readers of the parts of the clipboard.
  final DataTransferClipboardReaders readers;

  /// The writers of the parts of the clipboard.
  final DataTransferClipboardWriters writers;

  @override
  Future<void> writeText(String text) => writers.text(text);

  @override
  bool get canWriteImage => writers.canWriteImage();

  @override
  Future<void> writeImage(Future<Uint8List> bytes) => writers.image(bytes);

  late final _pastes = StreamController<DataTransferContent>.broadcast(
    onListen: () => HardwareKeyboard.instance.addHandler(_onKey),
    onCancel: () => HardwareKeyboard.instance.removeHandler(_onKey),
  );

  @override
  Future<DataTransferContent> read() async {
    var files = <DataTransferFile>[];
    var image = await _tryRead(readers.image);
    if (image != null && image.isNotEmpty) {
      var mimeType = dataTransferMimeTypeFromBytes(image) ?? 'image/png';
      var extension = dataTransferExtensionFromMimeType(mimeType) ?? 'png';
      files.add(
        DataTransferFile.fromBytes(
          image,
          name: 'image.$extension',
          mimeType: mimeType,
        ),
      );
    }
    if (!kIsWeb) {
      for (var entry in await _tryRead(readers.files) ?? const <String>[]) {
        if (entry.startsWith('file:')) {
          files.addAll(
            dataTransferParseUriList(
              entry,
              windows: defaultTargetPlatform == TargetPlatform.windows,
            ).paths.map(DataTransferXFile.path),
          );
        } else if (entry.isNotEmpty) {
          files.add(DataTransferXFile.path(entry));
        }
      }
    }
    // A link copied is text: DataTransferContent.links finds it.
    var text = await _tryRead(readers.text);
    return DataTransferContent(
      files: files,
      text: text == null || text.isEmpty ? null : text,
    );
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyV) {
      return false;
    }
    var keyboard = HardwareKeyboard.instance;
    if (!(keyboard.isControlPressed || keyboard.isMetaPressed) ||
        keyboard.isAltPressed ||
        dataTransferFocusInTextField()) {
      return false;
    }
    unawaited(
      read().then((content) {
        if (!content.isEmpty && !_pastes.isClosed) {
          _pastes.add(content);
        }
      }),
    );
    // Others may handle Ctrl+V too.
    return false;
  }

  @override
  Stream<DataTransferContent> get onPaste => _pastes.stream;

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _pastes.close();
  }
}

/// Whether the focus is in a text field (an `EditableText`): a paste there
/// goes to the field.
bool dataTransferFocusInTextField() {
  var context = FocusManager.instance.primaryFocus?.context;
  if (context == null || !context.mounted) {
    return false;
  }
  return context.widget is EditableText ||
      context.findAncestorWidgetOfExactType<EditableText>() != null;
}
