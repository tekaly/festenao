import 'content_blocks.dart';
import 'content_parts.dart';

/// The scheme of a reference to an image of the media library of a
/// project: `media:<imageId>` (a `TkMediaImage` record id).
const festenaoMediaImageScheme = 'media';

/// The scheme of a reference to a file of the media library of a project:
/// `file:<fileId>` (B1, not resolved yet).
const festenaoMediaFileScheme = 'file';

/// A valid media id: no space, no slash, no quote, 1 to 128 characters.
final _mediaId = RegExp(r'^[^\s/\\"\x27()<>]{1,128}$');

/// The url of the image [imageId] of the media library: `media:<imageId>`.
String festenaoMediaImageUrl(String imageId) =>
    '$festenaoMediaImageScheme:$imageId';

/// The url of the file [fileId] of the media library (a PDF):
/// `file:<fileId>`.
String festenaoMediaFileUrl(String fileId) =>
    '$festenaoMediaFileScheme:$fileId';

/// The image id of [url] when it is a `media:<imageId>` reference, null
/// otherwise.
String? festenaoMediaImageIdOf(String? url) =>
    _schemeIdOf(url, festenaoMediaImageScheme);

/// The file id of [url] when it is a `file:<fileId>` reference, null
/// otherwise.
String? festenaoMediaFileIdOf(String? url) =>
    _schemeIdOf(url, festenaoMediaFileScheme);

String? _schemeIdOf(String? url, String scheme) {
  if (url == null) {
    return null;
  }
  var trimmed = url.trim();
  var prefix = '$scheme:';
  if (trimmed.length <= prefix.length ||
      trimmed.substring(0, prefix.length).toLowerCase() != prefix) {
    return null;
  }
  var id = trimmed.substring(prefix.length);
  return _mediaId.hasMatch(id) ? id : null;
}

/// An image written in markdown: `![alt](url "title")`.
class FestenaoContentImage {
  /// Its alternative text as written (empty when none).
  final String alt;

  /// Its url (`media:<id>` for an image of the media library).
  final String url;

  /// Its title, null when none.
  final String? title;

  /// An image.
  const FestenaoContentImage({required this.url, this.alt = '', this.title});

  /// The id of the image of the media library, null for another url.
  String? get mediaImageId => festenaoMediaImageIdOf(url);

  /// The markdown of the image.
  String toMarkdown() {
    var title = this.title;
    return title == null ? '![$alt]($url)' : '![$alt]($url "$title")';
  }

  @override
  bool operator ==(Object other) =>
      other is FestenaoContentImage &&
      other.url == url &&
      other.alt == alt &&
      other.title == title;

  @override
  int get hashCode => Object.hash(url, alt, title);

  @override
  String toString() => toMarkdown();
}

/// A link written in markdown, `[label](url)`, with an optional
/// `{primary}` after it (a button style).
class FestenaoContentLink {
  /// The text of the link.
  final String label;

  /// Its url.
  final String url;

  /// True when written `{primary}` (the main button of a row).
  final bool primary;

  /// A link.
  const FestenaoContentLink({
    required this.label,
    required this.url,
    this.primary = false,
  });

  /// The markdown of the link.
  String toMarkdown() => primary ? '[$label]($url){primary}' : '[$label]($url)';

  @override
  bool operator ==(Object other) =>
      other is FestenaoContentLink &&
      other.label == label &&
      other.url == url &&
      other.primary == primary;

  @override
  int get hashCode => Object.hash(label, url, primary);

  @override
  String toString() => toMarkdown();
}

/// `![alt](url "title")` or `![alt](<url> "title")`.
final _image = RegExp(
  r'!\[([^\]\n]*)\]\(\s*<?([^\s<>)]+)>?(?:\s+"([^"\n]*)")?\s*\)',
);

/// `[label](url){primary}`, not an image.
final _link = RegExp(
  r'(?<!!)\[([^\]\n]+)\]\(\s*<?([^\s<>)]+)>?(?:\s+"[^"\n]*")?\s*\)(\{[^}\n]*\})?',
);

/// The images written in the markdown [text], in order.
List<FestenaoContentImage> festenaoContentImagesOf(String text) => [
  for (var match in _image.allMatches(text))
    FestenaoContentImage(
      alt: match.group(1)!.trim(),
      url: match.group(2)!,
      title: match.group(3),
    ),
];

/// The links written in the markdown [text] (images left out), in order.
List<FestenaoContentLink> festenaoContentLinksOf(String text) => [
  for (var match in _link.allMatches(text))
    FestenaoContentLink(
      label: match.group(1)!.trim(),
      url: match.group(2)!,
      primary: festenaoBlockAttributesParse(
        match.group(3)?.substring(1, match.group(3)!.length - 1),
      ).containsKey('primary'),
    ),
];

/// The ids of the images of the media library the markdown [content]
/// references (`media:<id>`: in its text, in its blocks, the image of a
/// split), each once, in order.
List<String> festenaoContentMediaImageIds(String? content) {
  if (content == null || !content.contains('$festenaoMediaImageScheme:')) {
    return const [];
  }
  var ids = <String>{};
  for (var part in festenaoContentParts(content)) {
    switch (part) {
      case FestenaoTextPart(:var text):
        for (var image in festenaoContentImagesOf(text)) {
          if (image.mediaImageId case var id?) {
            ids.add(id);
          }
        }
      case FestenaoBlockPart():
        if (festenaoMediaImageIdOf(part.attribute('image')) case var id?) {
          ids.add(id);
        }
        for (var image in festenaoContentImagesOf(part.body)) {
          if (image.mediaImageId case var id?) {
            ids.add(id);
          }
        }
    }
  }
  return ids.toList();
}

/// The ids of the files of the media library the markdown [content] links
/// to (`[label](file:<id>)`: in its text, in its blocks), each once, in
/// order.
List<String> festenaoContentMediaFileIds(String? content) {
  if (content == null || !content.contains('$festenaoMediaFileScheme:')) {
    return const [];
  }
  var ids = <String>{};
  for (var part in festenaoContentParts(content)) {
    var text = switch (part) {
      FestenaoTextPart(:var text) => text,
      FestenaoBlockPart(:var body) => body,
    };
    for (var link in festenaoContentLinksOf(text)) {
      if (festenaoMediaFileIdOf(link.url) case var id?) {
        ids.add(id);
      }
    }
  }
  return ids.toList();
}

/// The markdown [content] without its blocks, each replaced by plain
/// markdown: a carousel by its images, a split by its image then its text,
/// buttons by their links, a callout by its title (bold) and its text, an
/// unknown block by its body. For the plain text (descriptions, search),
/// the feeds and the readers that do not know the blocks.
///
/// The headings lose their attributes (`## Title {.display}` written
/// `## Title`). A content without a block nor such a heading comes back
/// unchanged.
String festenaoContentFlatMarkdown(String content) {
  // The headings without their attributes (`{.display}`).
  content = festenaoTextWithoutHeadingAttributes(content);
  var parts = festenaoContentParts(content);
  if (!parts.any((part) => part is FestenaoBlockPart)) {
    return content;
  }
  var buffer = StringBuffer();
  void paragraph(String markdown) {
    var text = markdown.trim();
    if (text.isEmpty) {
      return;
    }
    var written = buffer.toString();
    if (written.isNotEmpty && !written.endsWith('\n\n')) {
      buffer.write(written.endsWith('\n') ? '\n' : '\n\n');
    }
    buffer
      ..write(text)
      ..write('\n\n');
  }

  for (var part in parts) {
    switch (part) {
      case FestenaoTextPart(:var text):
        // After a block: its blank lines already there.
        if (buffer.toString().endsWith('\n\n')) {
          text = text.replaceFirst(RegExp(r'^(?:[ \t]*\r?\n)+'), '');
        }
        buffer.write(text);
      case FestenaoBlockPart():
        switch (part.name) {
          case festenaoBlockCarousel:
            for (var image in FestenaoCarouselBlock.of(part).images) {
              paragraph(image.toMarkdown());
            }
          case festenaoBlockSplit:
            var split = FestenaoSplitBlock.of(part);
            if (split.image case var image?) {
              paragraph(image.toMarkdown());
            }
            paragraph(split.body);
          case festenaoBlockButtons:
            for (var link in FestenaoButtonsBlock.of(part).links) {
              paragraph('[${link.label}](${link.url})');
            }
          case festenaoBlockCallout:
            var callout = FestenaoCalloutBlock.of(part);
            var title = [?callout.icon, ?callout.title].join(' ').trim();
            if (title.isNotEmpty) {
              paragraph('**$title**');
            }
            paragraph(callout.body);
          default:
            paragraph(part.body);
        }
    }
  }
  return buffer.toString();
}
