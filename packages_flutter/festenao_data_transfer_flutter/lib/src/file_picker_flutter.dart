import 'package:cross_file/cross_file.dart';
import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:file_selector/file_selector.dart' as file_selector;

import 'data_transfer_xfile.dart';

/// Opens the files of [acceptedTypeGroups] (file_selector's `openFiles`).
typedef DataTransferOpenFiles =
    Future<List<XFile>> Function({
      List<file_selector.XTypeGroup> acceptedTypeGroups,
    });

/// Opens a file of [acceptedTypeGroups] (file_selector's `openFile`).
typedef DataTransferOpenFile =
    Future<XFile?> Function({
      List<file_selector.XTypeGroup> acceptedTypeGroups,
    });

/// The file picker of the system, file_selector's dialog (Linux, macOS,
/// Windows, the web, Android, iOS).
class DataTransferFilePickerFlutter implements DataTransferFilePicker {
  /// Creates the picker; [openFiles] and [openFile] replace file_selector's
  /// (tests).
  DataTransferFilePickerFlutter({
    DataTransferOpenFiles? openFiles,
    DataTransferOpenFile? openFile,
  }) : _openFiles = openFiles ?? file_selector.openFiles,
       _openFile = openFile ?? file_selector.openFile;

  final DataTransferOpenFiles _openFiles;
  final DataTransferOpenFile _openFile;

  @override
  Future<List<DataTransferFile>> pick({
    List<String> extensions = const [],
    bool multiple = true,
  }) async {
    var groups = [
      if (extensions.isNotEmpty)
        file_selector.XTypeGroup(
          label: extensions.join(', '),
          extensions: extensions,
          // Where only types count (the web, iOS).
          mimeTypes: [
            for (var extension in extensions)
              ?dataTransferMimeTypeFromName('file.$extension'),
          ],
          uniformTypeIdentifiers: [
            for (var extension in extensions)
              ?_uniformTypeIdentifiers[extension],
          ],
        ),
    ];
    var files = multiple
        ? await _openFiles(acceptedTypeGroups: groups)
        : [?await _openFile(acceptedTypeGroups: groups)];
    return [
      for (var file in files) DataTransferXFile(file, isDirectory: false),
    ];
  }
}

/// The uniform type identifiers of macOS and iOS of the usual extensions.
const _uniformTypeIdentifiers = {
  'mp3': 'public.mp3',
  'png': 'public.png',
  'jpg': 'public.jpeg',
  'jpeg': 'public.jpeg',
  'gif': 'com.compuserve.gif',
  'webp': 'org.webmproject.webp',
  'pdf': 'com.adobe.pdf',
  'zip': 'public.zip-archive',
};
