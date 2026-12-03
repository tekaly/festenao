import 'content_media.dart';
import 'content_parts.dart';

/// The type of a PDF file.
const festenaoPdfType = 'application/pdf';

/// The largest file (a PDF) of the media library a content links to: 10 MB.
const festenaoContentFileMaxSize = 10 * 1000 * 1000;

/// The short name of the type of a file, written after its link: `PDF`
/// for [type] `application/pdf`, else the extension of [path] in capitals
/// (`DOCX`); null when unknown.
String? festenaoFileTypeLabel({String? type, String? path}) {
  if (type == festenaoPdfType) {
    return 'PDF';
  }
  if (path != null) {
    var name = path.split('/').last;
    var dot = name.lastIndexOf('.');
    if (dot > 0 && dot < name.length - 1) {
      var extension = name.substring(dot + 1);
      if (extension.length <= 5) {
        return extension.toUpperCase();
      }
    }
  }
  return null;
}

/// The [size] of a file in bytes, rounded for a reader: `850 ko`,
/// `1,2 Mo`, `12 Mo` in French ([lang] `fr`), `850 KB`, `1.2 MB`, `12 MB`
/// otherwise. Powers of 1000, as [festenaoContentFileMaxSize].
String festenaoFileSizeText(int size, {String lang = 'fr'}) {
  var fr = lang.toLowerCase().startsWith('fr');
  if (size < 1000) {
    return fr ? '$size o' : '$size B';
  }
  if (size < 1000 * 1000) {
    var kilo = (size / 1000).round();
    if (kilo < 1000) {
      return fr ? '$kilo ko' : '$kilo KB';
    }
  }
  var mega = size / (1000 * 1000);
  var text = mega < 10 ? mega.toStringAsFixed(1) : '${mega.round()}';
  if (text.endsWith('.0')) {
    text = text.substring(0, text.length - 2);
  }
  return fr ? '${text.replaceAll('.', ',')} Mo' : '$text MB';
}

/// What is written after the link to a file: `PDF, 1,2 Mo`; its type or
/// its size alone when the other is unknown, null when both are.
String? festenaoFileLabel({
  String? type,
  String? path,
  int? size,
  String lang = 'fr',
}) {
  var parts = [
    ?festenaoFileTypeLabel(type: type, path: path),
    if (size != null && size > 0) festenaoFileSizeText(size, lang: lang),
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// A file of the media library a content links to (`file:<id>`), resolved
/// for a reader.
class FestenaoContentFile {
  /// Where it opens (an absolute url).
  final String url;

  /// What is written after its link: `PDF, 1,2 Mo` ([festenaoFileLabel]),
  /// null for nothing.
  final String? label;

  /// A resolved file.
  const FestenaoContentFile({required this.url, this.label});
}

/// The file of the media library [fileId], null when missing.
typedef FestenaoContentFileResolver =
    FestenaoContentFile? Function(String fileId);

/// A link to a file of the media library: label, id, title.
final _fileLink = RegExp(
  r'(?<!!)\[([^\]\n]+)\]\(\s*<?file:([^\s<>)]+)>?(\s+"[^"\n]*")?\s*\)',
  caseSensitive: false,
);

/// The markdown [text] with its links to files of the media library
/// resolved by [resolve], for a markdown renderer that does not know them:
/// `[label](file:<id>)` written `[label](<url>) (PDF, 1,2 Mo)`, or `label`
/// alone when missing. Nothing changes inside fenced code.
String festenaoContentResolveFileLinks(
  String text,
  FestenaoContentFileResolver? resolve,
) {
  if (!text.toLowerCase().contains('$festenaoMediaFileScheme:')) {
    return text;
  }
  return festenaoContentMapLines(
    text,
    (line) => line.replaceAllMapped(_fileLink, (match) {
      var label = match.group(1)!;
      var fileId = festenaoMediaFileIdOf(
        '$festenaoMediaFileScheme:${match.group(2)}',
      );
      var file = fileId == null ? null : resolve?.call(fileId);
      if (file == null) {
        return label;
      }
      var link = '[$label](<${file.url}>${match.group(3) ?? ''})';
      var fileLabel = file.label;
      return (fileLabel == null || fileLabel.isEmpty)
          ? link
          : '$link ($fileLabel)';
    }),
  );
}
