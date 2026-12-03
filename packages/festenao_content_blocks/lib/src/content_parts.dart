/// A part of a content ([festenaoContentParts]): a run of markdown text or a
/// `:::` block.
sealed class FestenaoContentPart {
  const FestenaoContentPart();
}

/// A run of markdown text, as written (its line breaks kept).
class FestenaoTextPart extends FestenaoContentPart {
  /// The markdown text.
  final String text;

  /// A text part.
  const FestenaoTextPart(this.text);

  @override
  bool operator ==(Object other) =>
      other is FestenaoTextPart && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'FestenaoTextPart(${text.length} chars)';
}

/// A `:::` block: its [name] (lower case), its [attributes] (in their
/// order; a bare `key` is `'true'`, `.name` adds to `class`, `#name` is
/// `id`) and its [body], the markdown lines between its opening and closing
/// lines (each with its line break).
class FestenaoBlockPart extends FestenaoContentPart {
  /// The block name (`carousel`), lower case.
  final String name;

  /// Its attributes, in their order.
  final Map<String, String> attributes;

  /// Its body, markdown.
  final String body;

  /// A block.
  const FestenaoBlockPart(
    this.name, {
    this.attributes = const {},
    this.body = '',
  });

  /// The value of the attribute [key], null when not set.
  String? attribute(String key) => attributes[key];

  @override
  bool operator ==(Object other) =>
      other is FestenaoBlockPart &&
      other.name == name &&
      other.body == body &&
      _mapEquals(other.attributes, attributes);

  @override
  int get hashCode => Object.hash(name, body, attributes.length);

  @override
  String toString() => 'FestenaoBlockPart($name, $attributes)';
}

bool _mapEquals(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var entry in a.entries) {
    if (b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

/// The opening line of a block: `::: name {attributes}`, up to 3 spaces
/// before (4 make a code block).
final _openLine = RegExp(
  r'^ {0,3}:::[ \t]*([A-Za-z][A-Za-z0-9_-]*)[ \t]*(?:\{([^}\n]*)\})?[ \t]*$',
);

/// The closing line of a block: `:::` alone.
final _closeLine = RegExp(r'^ {0,3}:::[ \t]*$');

/// The opening (or closing) line of a fenced code block.
final _fenceLine = RegExp(r'^ {0,3}(`{3,}|~{3,})');

/// An attribute: `key`, `key=value`, `key="a value"`, `key='a value'`,
/// `.class` or `#id`.
final _attribute = RegExp(
  r'''([.#]?)([A-Za-z][A-Za-z0-9_-]*)(?:=(?:"([^"]*)"|'([^']*)'|([^\s"']+)))?''',
);

/// The lines of [text], each with its line break (`\n`, or `\r\n`).
List<String> _lines(String text) {
  var lines = <String>[];
  var start = 0;
  while (start < text.length) {
    var end = text.indexOf('\n', start);
    if (end < 0) {
      lines.add(text.substring(start));
      break;
    }
    lines.add(text.substring(start, end + 1));
    start = end + 1;
  }
  return lines;
}

/// [line] without its line break.
String _bare(String line) {
  if (line.endsWith('\r\n')) {
    return line.substring(0, line.length - 2);
  }
  if (line.endsWith('\n')) {
    return line.substring(0, line.length - 1);
  }
  return line;
}

/// The fence state of a markdown text, line by line: inside a fenced code
/// block nothing is a block line.
class _Fence {
  String? _marker;

  /// True while inside a fenced code block, [line] included when it opens
  /// or closes one.
  bool inside(String line) {
    var match = _fenceLine.firstMatch(line);
    var marker = _marker;
    if (marker == null) {
      if (match != null) {
        _marker = match.group(1);
        return true;
      }
      return false;
    }
    if (match != null) {
      var fence = match.group(1)!;
      if (fence[0] == marker[0] &&
          fence.length >= marker.length &&
          line.substring(match.end).trim().isEmpty) {
        _marker = null;
      }
    }
    return true;
  }
}

/// The attributes written in braces ([source], without them).
Map<String, String> festenaoBlockAttributesParse(String? source) {
  var attributes = <String, String>{};
  if (source == null) {
    return attributes;
  }
  for (var match in _attribute.allMatches(source)) {
    var prefix = match.group(1)!;
    var key = match.group(2)!;
    var value = match.group(3) ?? match.group(4) ?? match.group(5);
    switch (prefix) {
      case '.':
        var classes = attributes['class'];
        attributes['class'] = classes == null ? key : '$classes $key';
      case '#':
        attributes['id'] = key;
      default:
        attributes[key] = value ?? 'true';
    }
  }
  return attributes;
}

/// The parts of the markdown [content]: its text runs and its `:::` blocks
/// in order.
///
/// A block opens with `::: name` (optional attributes in braces) on its own
/// line and closes with a `:::` line; one not closed stays text, and so
/// does any `:::` line inside a fenced code block. Blocks do not nest. The
/// text parts keep the text as written: a content without a block is one
/// text part (none when empty).
List<FestenaoContentPart> festenaoContentParts(String content) {
  var parts = <FestenaoContentPart>[];
  if (content.isEmpty) {
    return parts;
  }
  // The quick way: no block possible.
  if (!content.contains(':::')) {
    return [FestenaoTextPart(content)];
  }
  var lines = _lines(content);
  var text = StringBuffer();
  void flushText() {
    if (text.isNotEmpty) {
      parts.add(FestenaoTextPart(text.toString()));
      text.clear();
    }
  }

  var fence = _Fence();
  var index = 0;
  while (index < lines.length) {
    var line = lines[index];
    if (fence.inside(line)) {
      text.write(line);
      index++;
      continue;
    }
    var open = _openLine.firstMatch(_bare(line));
    if (open != null) {
      // Its closing line, past the fenced code of its body.
      var bodyFence = _Fence();
      int? close;
      for (var i = index + 1; i < lines.length; i++) {
        if (bodyFence.inside(lines[i])) {
          continue;
        }
        if (_closeLine.hasMatch(_bare(lines[i]))) {
          close = i;
          break;
        }
      }
      if (close != null) {
        flushText();
        parts.add(
          FestenaoBlockPart(
            open.group(1)!.toLowerCase(),
            attributes: festenaoBlockAttributesParse(open.group(2)),
            body: lines.sublist(index + 1, close).join(),
          ),
        );
        index = close + 1;
        continue;
      }
    }
    text.write(line);
    index++;
  }
  flushText();
  return parts;
}

/// True when [content] holds at least one `:::` block.
bool festenaoContentHasBlocks(String? content) =>
    content != null &&
    content.contains(':::') &&
    festenaoContentParts(content).any((part) => part is FestenaoBlockPart);

/// [value] as written in an attribute: as is when a single word, quoted
/// otherwise.
String _attributeValue(String value) {
  if (value.isNotEmpty && RegExp(r'^[^\s"\x27{}]+$').hasMatch(value)) {
    return value;
  }
  return value.contains('"') ? "'$value'" : '"$value"';
}

/// The opening line of [block], without its line break:
/// `::: name {key=value .class #id}`.
String festenaoBlockOpenLine(FestenaoBlockPart block) {
  var tokens = <String>[];
  for (var entry in block.attributes.entries) {
    switch (entry.key) {
      case 'class':
        for (var name in entry.value.split(' ')) {
          if (name.isNotEmpty) {
            tokens.add('.$name');
          }
        }
      case 'id':
        tokens.add('#${entry.value}');
      default:
        tokens.add(
          entry.value == 'true'
              ? entry.key
              : '${entry.key}=${_attributeValue(entry.value)}',
        );
    }
  }
  return tokens.isEmpty
      ? '::: ${block.name}'
      : '::: ${block.name} {${tokens.join(' ')}}';
}

/// The markdown of [parts] ([festenaoContentParts] read back): the text
/// parts as they are, each block as its opening line, its body and its
/// closing line.
///
/// The parts of a canonical content (opening lines as
/// [festenaoBlockOpenLine] writes them, each block line ending with `\n`)
/// give it back as it was.
String festenaoContentWrite(Iterable<FestenaoContentPart> parts) {
  var buffer = StringBuffer();
  for (var part in parts) {
    switch (part) {
      case FestenaoTextPart(:var text):
        buffer.write(text);
      case FestenaoBlockPart():
        var written = buffer.toString();
        if (written.isNotEmpty && !written.endsWith('\n')) {
          buffer.write('\n');
        }
        buffer.writeln(festenaoBlockOpenLine(part));
        var body = part.body;
        buffer.write(body);
        if (body.isNotEmpty && !body.endsWith('\n')) {
          buffer.write('\n');
        }
        buffer.writeln(':::');
    }
  }
  return buffer.toString();
}
