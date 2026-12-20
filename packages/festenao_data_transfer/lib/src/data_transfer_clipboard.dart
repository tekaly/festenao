import 'dart:async';
import 'dart:typed_data';

import 'data_transfer_clipboard_writer.dart';
import 'data_transfer_content.dart';
import 'data_transfer_file.dart';
import 'mime_type.dart';

/// The clipboard of the platform, for more than text: an image copied, files
/// copied in a file manager, text, links.
///
/// The Flutter version reads the clipboard of the system (Ctrl+V, Cmd+V),
/// the web version the `paste` events of the page and
/// `navigator.clipboard`. [DataTransferClipboardMemory] is the one of the
/// tests.
abstract class DataTransferClipboard {
  /// What the clipboard holds now, for a Paste button: an image (a file
  /// named `image.png`...), files copied in a file manager, text.
  ///
  /// [DataTransferContent.empty] when it holds nothing readable, or when the
  /// platform refuses (a browser asks the user first, some do not read
  /// images at all): never throws.
  Future<DataTransferContent> read();

  /// What the user pastes (Ctrl+V, Cmd+V, the Paste of a browser menu)
  /// while the focus is not in a text field (a text field keeps its own
  /// paste); a broadcast stream, listened to only while it has listeners.
  Stream<DataTransferContent> get onPaste;

  /// Stops listening to the platform; [onPaste] is closed.
  void dispose();
}

/// A clipboard in memory: [content] is what [read] answers, [paste]
/// sends a paste; written ([writeText], [writeImage]), it holds what was
/// written, as the clipboard of the system.
class DataTransferClipboardMemory
    implements DataTransferClipboard, DataTransferClipboardWriter {
  /// Creates a clipboard holding [content]; [canWriteImage] false makes
  /// it a clipboard that cannot hold an image.
  DataTransferClipboardMemory({
    this.content = DataTransferContent.empty,
    this.canWriteImage = true,
  });

  /// What the clipboard holds.
  DataTransferContent content;

  @override
  bool canWriteImage;

  @override
  Future<void> writeText(String text) async {
    content = DataTransferContent(text: text);
  }

  /// Holds the image as a file named `image.<extension>`, its bytes as
  /// given (not made a PNG); throws an [UnsupportedError] when
  /// [canWriteImage] is false, an [ArgumentError] when the bytes are not
  /// an image.
  @override
  Future<void> writeImage(Future<Uint8List> bytes) async {
    var image = await bytes;
    if (!canWriteImage) {
      throw UnsupportedError('No image in this clipboard');
    }
    var mimeType = dataTransferMimeTypeFromBytes(image);
    if (!dataTransferIsImageMimeType(mimeType)) {
      throw ArgumentError.value(mimeType, 'bytes', 'Not an image');
    }
    var extension = dataTransferExtensionFromMimeType(mimeType!) ?? 'png';
    content = DataTransferContent(
      files: [
        DataTransferFile.fromBytes(
          image,
          name: 'image.$extension',
          mimeType: mimeType,
        ),
      ],
    );
  }

  final _pastes = StreamController<DataTransferContent>.broadcast();

  @override
  Future<DataTransferContent> read() async => content;

  @override
  Stream<DataTransferContent> get onPaste => _pastes.stream;

  /// The user pastes [pasted] ([content] when null).
  void paste([DataTransferContent? pasted]) {
    _pastes.add(pasted ?? content);
  }

  @override
  void dispose() {
    _pastes.close();
  }
}
