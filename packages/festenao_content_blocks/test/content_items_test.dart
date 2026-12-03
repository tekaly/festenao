import 'package:festenao_content_blocks/festenao_content_blocks.dart';
import 'package:test/test.dart';

void main() {
  group('items', () {
    test('canonical: parse then write gives the same text', () {
      const contents = [
        '',
        'Hello\n',
        '# Title\n\nSome text.\n\n- a\n- b\n',
        ('## Le lieu {.display}\n\nText.\n\n'
            '::: carousel {ratio=4/3 autoplay=5}\n'
            '![Scène](media:a1)\n![](media:b2)\n'
            ':::\n\n'
            '::: split {image=media:a1 side=right}\n'
            'Beside.\n\nMore.\n'
            ':::\n\n'
            'Between.\n\n'
            '::: buttons {align=center}\n'
            '[Plaquette](file:f1){primary}\n[Site](https://example.org)\n'
            ':::\n\n'
            '::: callout {kind=tip title="Bon à savoir" icon=💡}\n'
            'Note.\n'
            ':::\n\n'
            '::: mystery {x=1}\n'
            'Kept.\n'
            ':::\n'),
        '```\n::: carousel\n:::\n```\n',
      ];
      for (var content in contents) {
        expect(
          festenaoContentWriteItems(festenaoContentItems(content)),
          content,
          reason: content,
        );
      }
    });

    test('blank texts dropped, texts trimmed of blank lines', () {
      var items = festenaoContentItems(
        '\n\nIntro\n\n\n::: callout\nA\n:::\n\n\n::: buttons\n:::\n  \n',
      );
      expect(items, [
        const FestenaoTextPart('Intro\n'),
        const FestenaoBlockPart('callout', body: 'A\n'),
        const FestenaoBlockPart('buttons'),
      ]);
      expect(
        festenaoContentWriteItems(items),
        'Intro\n\n::: callout\nA\n:::\n\n::: buttons\n:::\n',
      );
      // Indented code kept (only blank lines trimmed).
      expect(festenaoContentItems('\n    code\n\n'), [
        const FestenaoTextPart('    code\n'),
      ]);
      // An empty text item written as nothing.
      expect(
        festenaoContentWriteItems([
          const FestenaoTextPart(''),
          const FestenaoTextPart('A'),
        ]),
        'A\n',
      );
    });

    test('block with attributes set, removed, kept in order', () {
      var block =
          festenaoContentParts(
                '::: carousel {ratio=16/9 x=1 fit=contain}\n![](media:a)\n:::\n',
              ).single
              as FestenaoBlockPart;
      var changed = festenaoBlockWith(
        block,
        attributes: {'ratio': '4/3', 'fit': null, 'autoplay': '5'},
        body: festenaoCarouselBody([
          const FestenaoContentImage(url: 'media:b', alt: 'B'),
        ]),
      );
      expect(
        festenaoContentWrite([changed]),
        '::: carousel {ratio=4/3 x=1 autoplay=5}\n![B](media:b)\n:::\n',
      );
      expect(
        festenaoButtonsBody([
          const FestenaoContentLink(label: 'A', url: 'file:f', primary: true),
          const FestenaoContentLink(label: 'B', url: 'https://b.org'),
        ]),
        '[A](file:f){primary}\n[B](https://b.org)\n',
      );
      expect(festenaoBlockBody('\n\nText\n\n'), 'Text\n');
      expect(
        festenaoContentWrite([festenaoNewBlock(festenaoBlockCallout)]),
        '::: callout {kind=note}\n:::\n',
      );
    });
  });
}
