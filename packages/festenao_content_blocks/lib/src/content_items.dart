import 'content_blocks.dart';
import 'content_media.dart';
import 'content_parts.dart';

/// True when [line] holds only spaces (or nothing).
bool _isBlank(String line) => line.trim().isEmpty;

/// [text] without its blank lines at the start and at the end, ending with
/// a line break; empty when [text] is blank.
String _trimBlankLines(String text) {
  var lines = text.split('\n');
  var start = 0;
  while (start < lines.length && _isBlank(lines[start])) {
    start++;
  }
  var end = lines.length;
  while (end > start && _isBlank(lines[end - 1])) {
    end--;
  }
  if (start == end) {
    return '';
  }
  return '${lines.sublist(start, end).join('\n')}\n';
}

/// The items of [content] for a block editor: its parts
/// ([festenaoContentParts]) without the blank text parts, each text part
/// without its blank lines at the start and at the end.
///
/// [festenaoContentWriteItems] writes them back; for a canonical content
/// (as [festenaoContentWriteItems] writes it) it gives [content] again.
List<FestenaoContentPart> festenaoContentItems(String content) => [
  for (var part in festenaoContentParts(content))
    switch (part) {
      FestenaoTextPart(:var text) => FestenaoTextPart(_trimBlankLines(text)),
      FestenaoBlockPart() => part,
    },
]..removeWhere((part) => part is FestenaoTextPart && part.text.isEmpty);

/// The canonical markdown of [items] (a block editor's): each item, a text
/// without its blank lines at the start and at the end, a block as
/// [festenaoContentWrite] writes it, separated by a blank line; the blank
/// texts left out.
String festenaoContentWriteItems(Iterable<FestenaoContentPart> items) {
  var written = <String>[];
  for (var item in items) {
    var text = switch (item) {
      FestenaoTextPart(:var text) => _trimBlankLines(text),
      FestenaoBlockPart() => festenaoContentWrite([item]),
    };
    if (text.isNotEmpty) {
      written.add(text);
    }
  }
  return written.join('\n');
}

/// [block] with the attributes of [attributes] set (a null or empty value
/// removes it), the others kept in their order (a new one added at the
/// end), and [body] when given.
FestenaoBlockPart festenaoBlockWith(
  FestenaoBlockPart block, {
  Map<String, String?> attributes = const {},
  String? body,
}) {
  var result = {...block.attributes};
  for (var MapEntry(:key, :value) in attributes.entries) {
    if (value == null || value.isEmpty) {
      result.remove(key);
    } else {
      result[key] = value;
    }
  }
  return FestenaoBlockPart(
    block.name,
    attributes: result,
    body: body ?? block.body,
  );
}

/// The body of a block: [text] without its blank lines at the start and
/// at the end, ending with a line break (empty when blank).
String festenaoBlockBody(String text) => _trimBlankLines(text);

/// The body of a carousel: its [images], one a line.
String festenaoCarouselBody(Iterable<FestenaoContentImage> images) =>
    [for (var image in images) '${image.toMarkdown()}\n'].join();

/// The body of a row of buttons: its [links], one a line.
String festenaoButtonsBody(Iterable<FestenaoContentLink> links) =>
    [for (var link in links) '${link.toMarkdown()}\n'].join();

/// A new block named [name] as a block editor inserts it: a carousel, an
/// image beside a text, buttons and a callout with their defaults.
FestenaoBlockPart festenaoNewBlock(String name) => switch (name) {
  festenaoBlockCallout => FestenaoBlockPart(
    name,
    attributes: const {'kind': 'note'},
  ),
  _ => FestenaoBlockPart(name),
};
