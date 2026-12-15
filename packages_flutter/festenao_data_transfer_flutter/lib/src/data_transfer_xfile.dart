import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:flutter/foundation.dart';

import 'is_directory_stub.dart' if (dart.library.io) 'is_directory_io.dart';

/// A [DataTransferFile] over a cross_file [XFile]: a file dropped
/// (desktop_drop gives them), picked, or a path of the computer.
class DataTransferXFile extends DataTransferFile {
  /// Wraps [xFile]; [isDirectory] when given, else a [DropItemDirectory] or
  /// a folder of the computer.
  DataTransferXFile(this.xFile, {bool? isDirectory})
    : isDirectory =
          isDirectory ??
          (xFile is DropItemDirectory ||
              (!kIsWeb &&
                  xFile.path.isNotEmpty &&
                  dataTransferIsDirectoryPath(xFile.path)));

  /// The file of the path [path] on the computer (not on the web).
  DataTransferXFile.path(String path) : this(XFile(path));

  /// The file wrapped.
  final XFile xFile;

  @override
  final bool isDirectory;

  /// The last part of the path: cross_file splits it on the separator of
  /// the host only, so a Windows path written with `/` (`C:/Music/a.mp3`)
  /// would keep its folders; `/` is never part of a file name.
  @override
  String get name {
    var name = xFile.name;
    return name.substring(name.lastIndexOf('/') + 1);
  }

  /// The path of the file on the computer; null on the web (cross_file
  /// gives a blob url there) or when it has none.
  @override
  String? get path => kIsWeb || xFile.path.isEmpty ? null : xFile.path;

  @override
  String? get mimeType {
    var type = xFile.mimeType;
    if (type != null && type.isNotEmpty) {
      return type;
    }
    return dataTransferMimeTypeFromName(name);
  }

  /// The files of the folder on the computer and of its sub folders,
  /// sorted by path; empty for a file, on the web, or when it cannot be
  /// read.
  @override
  Future<List<DataTransferFile>> listFiles() async {
    var path = this.path;
    if (!isDirectory || path == null) {
      return const [];
    }
    return [
      for (var filePath in await dataTransferListFilePaths(path))
        DataTransferXFile(XFile(filePath), isDirectory: false),
    ];
  }

  @override
  Future<int> length() => xFile.length();

  @override
  Future<Uint8List> readAsBytes() {
    if (isDirectory) {
      throw StateError('$path is a folder');
    }
    return xFile.readAsBytes();
  }
}

/// A link with a scheme of more than one letter (not a Windows drive,
/// `C:`) and not a file link; null otherwise.
Uri? _nonFileLink(String text) {
  var uri = Uri.tryParse(text.trim());
  if (uri == null || uri.scheme.length < 2 || uri.isScheme('file')) {
    return null;
  }
  return uri;
}

/// The content of a drop of desktop_drop: its [files] (the folders
/// included, without their children) and its [rawText].
///
/// A link dragged from a page (desktop_drop gives it as a file whose path is
/// the url on Linux) is one of [DataTransferContent.uris]; [rawText] is the
/// [DataTransferContent.text] unless it is only a list of uris (the files
/// themselves on Linux).
DataTransferContent dataTransferContentFromDrop(
  List<XFile> files, {
  String? rawText,
}) {
  var dropped = <DataTransferFile>[];
  var uris = <Uri>[];
  void addUri(Uri uri) {
    if (!uris.contains(uri)) {
      uris.add(uri);
    }
  }

  for (var file in files) {
    var link = kIsWeb ? null : _nonFileLink(file.path);
    if (link != null) {
      addUri(link);
    } else {
      dropped.add(DataTransferXFile(file));
    }
  }
  String? text;
  if (rawText != null && rawText.trim().isNotEmpty) {
    var lines = [
      for (var line in rawText.split(RegExp(r'\r?\n')))
        if (line.trim().isNotEmpty && !line.startsWith('#')) line.trim(),
    ];
    var uriList = lines.every((line) {
      var uri = Uri.tryParse(line);
      return uri != null && uri.scheme.length > 1 && !line.contains(' ');
    });
    if (uriList) {
      dataTransferParseUriList(rawText).uris.forEach(addUri);
    } else {
      text = rawText;
    }
  }
  return DataTransferContent(files: dropped, text: text, uris: uris);
}
