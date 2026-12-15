import 'dart:io';

/// Whether [path] is a folder of the computer.
bool dataTransferIsDirectoryPath(String path) =>
    FileSystemEntity.isDirectorySync(path);

/// The paths of the files of the folder [path] and of its sub folders,
/// sorted (links not followed); empty when it cannot be read.
Future<List<String>> dataTransferListFilePaths(String path) async {
  try {
    var paths = [
      await for (var entity in Directory(
        path,
      ).list(recursive: true, followLinks: false))
        if (entity is File) entity.path,
    ];
    return paths..sort();
  } on FileSystemException {
    return const [];
  }
}
