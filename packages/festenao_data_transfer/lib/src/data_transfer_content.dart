import 'data_transfer_file.dart';

/// What a drop or the clipboard carries: [files] (or an image of the
/// clipboard, as a file), [text], [uris] (the `text/uri-list` of a link
/// dragged from a browser).
class DataTransferContent {
  /// Creates a content; every part is optional.
  const DataTransferContent({
    this.files = const [],
    this.text,
    this.uris = const [],
  });

  /// Nothing: an empty clipboard, a drop of nothing usable.
  static const empty = DataTransferContent();

  /// The files, in the order given (the folders dropped included, see
  /// [DataTransferFile.isDirectory]).
  final List<DataTransferFile> files;

  /// The text (`text/plain`), null when there is none.
  final String? text;

  /// The links of a `text/uri-list` (a link or an image dragged from a
  /// page), file links excluded (they are [files]).
  final List<Uri> uris;

  /// Whether it carries nothing.
  bool get isEmpty => files.isEmpty && (text?.isEmpty ?? true) && uris.isEmpty;

  /// The images of [files].
  List<DataTransferFile> get images => [
    for (var file in files)
      if (file.isImage) file,
  ];

  /// The http and https links: [uris], else the lines of [text] that are
  /// whole links (a link copied as text), without duplicates.
  List<Uri> get links {
    var links = <Uri>[];
    void add(Uri uri) {
      if ((uri.isScheme('http') || uri.isScheme('https')) &&
          uri.host.isNotEmpty &&
          !links.contains(uri)) {
        links.add(uri);
      }
    }

    uris.forEach(add);
    if (links.isEmpty) {
      for (var line in (text ?? '').split(RegExp(r'\s*\n\s*'))) {
        var trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.contains(RegExp(r'\s'))) {
          continue;
        }
        var uri = Uri.tryParse(trimmed);
        if (uri != null) {
          add(uri);
        }
      }
    }
    return links;
  }

  /// The files of [files] whose name ends with one of [extensions] (lower
  /// case, without the dot: `mp3`), folders excluded.
  List<DataTransferFile> filesWithExtension(Iterable<String> extensions) {
    var set = extensions.map((extension) => '.${extension.toLowerCase()}');
    return [
      for (var file in files)
        if (!file.isDirectory &&
            set.any((extension) => file.name.toLowerCase().endsWith(extension)))
          file,
    ];
  }

  /// The [files], each folder replaced by the files it holds
  /// ([DataTransferFile.listFiles]): what a drop of files and folders
  /// opens.
  Future<List<DataTransferFile>> expandFolders() async => [
    for (var file in files)
      if (file.isDirectory) ...await file.listFiles() else file,
  ];

  @override
  String toString() {
    var parts = [
      if (files.isNotEmpty) 'files: $files',
      if (text != null) 'text: ${text!.length} chars',
      if (uris.isNotEmpty) 'uris: $uris',
    ];
    return 'DataTransferContent(${parts.join(', ')})';
  }
}

/// Parses a `text/uri-list` (one uri per line, `#` comments): the file
/// links (`file:///...`) apart from the other ones.
///
/// Returns the paths of the file links (decoded, as the platform writes
/// them with [windows] true) and the other links. A line that is not a link,
/// or the link of a file without a path here (`file://nas/music/a.mp3` out of
/// windows), is left out.
({List<String> paths, List<Uri> uris}) dataTransferParseUriList(
  String uriList, {
  bool windows = false,
}) {
  var paths = <String>[];
  var uris = <Uri>[];
  for (var line in uriList.split(RegExp(r'\r?\n'))) {
    var trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      continue;
    }
    var uri = Uri.tryParse(trimmed);
    if (uri == null) {
      continue;
    }
    if (uri.isScheme('file')) {
      try {
        paths.add(uri.toFilePath(windows: windows));
      } on UnsupportedError catch (_) {
        // A host or an unescaped `#`: the other files are still taken.
      }
    } else {
      uris.add(uri);
    }
  }
  return (paths: paths, uris: uris);
}
