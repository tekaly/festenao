/// Whether [path] is a folder of the computer: never on the web.
bool dataTransferIsDirectoryPath(String path) => false;

/// The paths of the files of the folder [path]: none on the web.
Future<List<String>> dataTransferListFilePaths(String path) async => const [];
