/// Drop and clipboard of festenao_data_transfer in a browser, on
/// package:web only: usable from a jaspr or a funi page, a plain web app.
library;

export 'src/clipboard_writer_web.dart'
    show DataTransferClipboardWriterWeb, dataTransferWebImageToPng;
export 'src/data_transfer_web.dart'
    show
        DataTransferClipboardWeb,
        DataTransferDropZoneWeb,
        DataTransferFilePickerWeb,
        DataTransferWebFile,
        dataTransferContentFromBrowser,
        dataTransferIsTextField;
