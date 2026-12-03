import 'package:festenao_content_blocks/festenao_content_blocks.dart';
import 'package:test/test.dart';

void main() {
  group('festenaoTextSegments', () {
    test('a text without heading attributes is one segment', () {
      expect(festenaoTextSegments(''), isEmpty);
      const text = '# Titre\n\nUn paragraphe {pas une classe}.\n';
      expect(festenaoTextSegments(text), [const FestenaoMarkdownSegment(text)]);
      // Text in braces that is not classes or ids stays the heading's.
      expect(festenaoTextSegments('## Prix {en euros}\n'), [
        const FestenaoMarkdownSegment('## Prix {en euros}\n'),
      ]);
    });

    test('display headings and anchors apart', () {
      var segments = festenaoTextSegments(
        'Avant.\n\n## Nos activités {.display}\nAprès.\n'
        '### Bas de page {#fin .inconnue}\n',
      );
      expect(segments, [
        const FestenaoMarkdownSegment('Avant.\n\n'),
        const FestenaoHeadingSegment(2, 'Nos activités', classes: ['display']),
        const FestenaoMarkdownSegment('Après.\n'),
        // An unknown class dropped, the id kept.
        const FestenaoHeadingSegment(3, 'Bas de page', id: 'fin'),
      ]);
      var display = segments[1] as FestenaoHeadingSegment;
      expect(display.isDisplay, isTrue);
      expect(display.toMarkdown(), '## Nos activités');
    });

    test('nothing inside fenced code', () {
      const text = '```\n## Code {.display}\n```\n';
      expect(festenaoTextSegments(text), [const FestenaoMarkdownSegment(text)]);
    });
  });

  test('the flat markdown drops the heading attributes', () {
    expect(
      festenaoTextWithoutHeadingAttributes('# Titre {.display}\nTexte\n'),
      '# Titre\nTexte\n',
    );
    const plain = '# Titre\n\nTexte\n';
    expect(identical(festenaoTextWithoutHeadingAttributes(plain), plain), true);
    expect(
      festenaoContentFlatMarkdown(
        '::: split {image=media:a}\n## Brochure {.display}\nTexte\n:::\n',
      ),
      '![](media:a)\n\n## Brochure\nTexte\n\n',
    );
  });
}
