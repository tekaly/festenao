import 'dart:typed_data';

import 'package:festenao_data_transfer_web/data_transfer_web.dart';

const _writer = DataTransferClipboardWriterWeb();

/// A browser with `ClipboardItem`, in a secure context.
bool platformCanWriteImage() => _writer.canWriteImage;

/// `navigator.clipboard`, as a PNG (the user action kept, see
/// [DataTransferClipboardWriterWeb]).
Future<void> platformWriteImage(Future<Uint8List> bytes) =>
    _writer.writeImage(bytes);
