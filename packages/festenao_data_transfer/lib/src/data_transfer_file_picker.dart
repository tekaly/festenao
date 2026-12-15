import 'data_transfer_file.dart';

/// Asks the user for files to open: the file dialog of the system, the file
/// input of a browser.
///
/// The web version (festenao_data_transfer_web) uses a file input, the
/// Flutter version (festenao_data_transfer_flutter) file_selector.
/// [DataTransferFilePickerMemory] is the one of the tests.
abstract class DataTransferFilePicker {
  /// The files the user chose, empty when cancelled: of [extensions]
  /// (lower case, without the dot: `mp3`; any file when empty), several
  /// when [multiple]. A browser opens its dialog from a tap only: call it
  /// from one.
  Future<List<DataTransferFile>> pick({
    List<String> extensions = const [],
    bool multiple = true,
  });
}

/// A file picker in memory: [pick] answers the first of [toPick] (nothing
/// once empty) and keeps what it was asked in [requests].
class DataTransferFilePickerMemory implements DataTransferFilePicker {
  /// The answers of the next calls of [pick], first first.
  final toPick = <List<DataTransferFile>>[];

  /// The calls of [pick], oldest first.
  final requests = <({List<String> extensions, bool multiple})>[];

  @override
  Future<List<DataTransferFile>> pick({
    List<String> extensions = const [],
    bool multiple = true,
  }) async {
    requests.add((extensions: extensions, multiple: multiple));
    return toPick.isEmpty ? const [] : toPick.removeAt(0);
  }
}
