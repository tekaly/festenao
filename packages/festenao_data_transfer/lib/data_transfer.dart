/// What a drop or the clipboard carries, and the clipboard (read and
/// written), a drop zone and a file picker as interfaces, in pure Dart: the Flutter version
/// (festenao_data_transfer_flutter) and the web version
/// (festenao_data_transfer_web) implement them.
library;

export 'src/data_transfer_clipboard.dart'
    show DataTransferClipboard, DataTransferClipboardMemory;
export 'src/data_transfer_clipboard_writer.dart'
    show DataTransferClipboardWriter;
export 'src/data_transfer_content.dart'
    show DataTransferContent, dataTransferParseUriList;
export 'src/data_transfer_drop_zone.dart'
    show DataTransferDropZone, DataTransferDropZoneMemory;
export 'src/data_transfer_file.dart' show DataTransferFile;
export 'src/data_transfer_file_picker.dart'
    show DataTransferFilePicker, DataTransferFilePickerMemory;
export 'src/mime_type.dart'
    show
        dataTransferExtensionFromMimeType,
        dataTransferFileExtension,
        dataTransferIsImageMimeType,
        dataTransferMimeTypeFromBytes,
        dataTransferMimeTypeFromName;
