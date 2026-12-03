import 'package:festenao_content_blocks/festenao_content_blocks.dart';
import 'package:test/test.dart';

const _post = '''
Le début de l'article.

::: carousel {ratio=4/3}
![La scène, samedi soir](media:img1)
![Le public](media:img2 "Merci !")
:::

La suite, avec ![un plan](media:img3).

::: split {image=media:img4 side=right width=1/2 alt="La plaquette"}
## Nos activités {.display}

🏀 Sport, 🎶 musique.
:::

::: buttons {align=center}
[Télécharger la plaquette](https://example.org/plaquette.pdf){primary}
[Nous écrire](mailto:contact@example.org)
:::

::: callout {kind=tip title="Bon à savoir" icon=💡}
Les inscriptions ouvrent en **septembre**.
:::
''';

void main() {
  group('parts', () {
    test('a content without a block: one text part', () {
      expect(festenaoContentParts(''), isEmpty);
      expect(festenaoContentParts('# Hello\n\nWorld'), [
        const FestenaoTextPart('# Hello\n\nWorld'),
      ]);
      expect(festenaoContentHasBlocks('Une liste ::: pas un bloc'), isFalse);
      expect(festenaoContentHasBlocks(null), isFalse);
    });

    test('texts and blocks in order', () {
      var parts = festenaoContentParts(_post);
      expect(parts.map((part) => part.runtimeType), [
        FestenaoTextPart,
        FestenaoBlockPart,
        FestenaoTextPart,
        FestenaoBlockPart,
        FestenaoTextPart,
        FestenaoBlockPart,
        FestenaoTextPart,
        FestenaoBlockPart,
      ]);
      expect((parts[0] as FestenaoTextPart).text, "Le début de l'article.\n\n");
      var carousel = parts[1] as FestenaoBlockPart;
      expect(carousel.name, festenaoBlockCarousel);
      expect(carousel.attributes, {'ratio': '4/3'});
      expect(
        carousel.body,
        '![La scène, samedi soir](media:img1)\n'
        '![Le public](media:img2 "Merci !")\n',
      );
      expect(
        (parts[2] as FestenaoTextPart).text,
        '\nLa suite, avec ![un plan](media:img3).\n\n',
      );
      var split = parts[3] as FestenaoBlockPart;
      expect(split.attributes, {
        'image': 'media:img4',
        'side': 'right',
        'width': '1/2',
        'alt': 'La plaquette',
      });
      var callout = parts[7] as FestenaoBlockPart;
      expect(callout.attributes, {
        'kind': 'tip',
        'title': 'Bon à savoir',
        'icon': '💡',
      });
      expect(festenaoContentHasBlocks(_post), isTrue);
    });

    test('not a block: unclosed, in a fenced code block, indented', () {
      var unclosed = 'Avant\n::: carousel\n![a](media:x)\n';
      expect(festenaoContentParts(unclosed), [FestenaoTextPart(unclosed)]);
      var fenced = '```\n::: carousel\n![a](media:x)\n:::\n```\nAprès\n';
      expect(festenaoContentParts(fenced), [FestenaoTextPart(fenced)]);
      var indented = '    ::: carousel\n    :::\n';
      expect(festenaoContentParts(indented), [FestenaoTextPart(indented)]);
      // A fenced code block inside a block body: its ::: line is code.
      var codeInside = '::: callout\n```md\n:::\n```\n:::\nAprès\n';
      var parts = festenaoContentParts(codeInside);
      expect(parts, [
        const FestenaoBlockPart('callout', body: '```md\n:::\n```\n'),
        const FestenaoTextPart('Après\n'),
      ]);
    });

    test('attributes', () {
      expect(festenaoBlockAttributesParse(null), isEmpty);
      expect(
        festenaoBlockAttributesParse(
          'autoplay ratio=16/9 title="Deux mots" alt=\'Il a dit "oui"\' '
          '.wide .dark #activites',
        ),
        {
          'autoplay': 'true',
          'ratio': '16/9',
          'title': 'Deux mots',
          'alt': 'Il a dit "oui"',
          'class': 'wide dark',
          'id': 'activites',
        },
      );
    });

    test('names are lower case, an unknown block kept', () {
      var parts = festenaoContentParts(
        '::: Gallery {columns=3}\n![a](b)\n:::\n',
      );
      var block = parts.single as FestenaoBlockPart;
      expect(block.name, 'gallery');
      expect(festenaoBlockIsKnown(block), isFalse);
      expect(block.body, '![a](b)\n');
    });

    test('written back as written (canonical)', () {
      expect(festenaoContentWrite(festenaoContentParts(_post)), _post);
      // Not canonical: the opening line rewritten, nothing else.
      expect(
        festenaoContentWrite(
          festenaoContentParts(':::carousel{ratio=16/9}\n![a](b)\n:::'),
        ),
        '::: carousel {ratio=16/9}\n![a](b)\n:::\n',
      );
      // A block after a text without its line break.
      expect(
        festenaoContentWrite([
          const FestenaoTextPart('Avant'),
          const FestenaoBlockPart(
            'callout',
            attributes: {'title': 'Deux mots', 'class': 'wide', 'id': 'x'},
            body: 'Texte',
          ),
          const FestenaoTextPart('Après\n'),
        ]),
        'Avant\n::: callout {title="Deux mots" .wide #x}\nTexte\n:::\nAprès\n',
      );
    });
  });

  group('blocks', () {
    test('carousel', () {
      var block = FestenaoCarouselBlock.of(
        festenaoContentParts(_post)[1] as FestenaoBlockPart,
      );
      expect(block.images, [
        const FestenaoContentImage(
          url: 'media:img1',
          alt: 'La scène, samedi soir',
        ),
        const FestenaoContentImage(
          url: 'media:img2',
          alt: 'Le public',
          title: 'Merci !',
        ),
      ]);
      expect(block.images.first.mediaImageId, 'img1');
      expect(block.ratio, 4 / 3);
      expect(block.fit, 'cover');
      expect(block.autoplay, isNull);
      var defaults = FestenaoCarouselBlock.of(
        const FestenaoBlockPart(
          'carousel',
          attributes: {'ratio': '0/0', 'fit': 'stretch', 'autoplay': '1'},
        ),
      );
      expect(defaults.ratio, FestenaoCarouselBlock.defaultRatio);
      expect(defaults.fit, 'cover');
      expect(defaults.autoplay, isNull);
      expect(
        FestenaoCarouselBlock.of(
          const FestenaoBlockPart('carousel', attributes: {'autoplay': '5'}),
        ).autoplay,
        5,
      );
    });

    test('split', () {
      var block = FestenaoSplitBlock.of(
        festenaoContentParts(_post)[3] as FestenaoBlockPart,
      );
      expect(block.image!.mediaImageId, 'img4');
      expect(block.image!.alt, 'La plaquette');
      expect(block.side, 'right');
      expect(block.width, '1/2');
      expect(block.widthFraction, 0.5);
      expect(block.align, 'top');
      expect(block.body, startsWith('## Nos activités'));
      expect(
        FestenaoSplitBlock.of(const FestenaoBlockPart('split')).image,
        isNull,
      );
    });

    test('buttons', () {
      var block = FestenaoButtonsBlock.of(
        festenaoContentParts(_post)[5] as FestenaoBlockPart,
      );
      expect(block.align, 'center');
      expect(block.links, [
        const FestenaoContentLink(
          label: 'Télécharger la plaquette',
          url: 'https://example.org/plaquette.pdf',
          primary: true,
        ),
        const FestenaoContentLink(
          label: 'Nous écrire',
          url: 'mailto:contact@example.org',
        ),
      ]);
    });

    test('callout', () {
      var block = FestenaoCalloutBlock.of(
        festenaoContentParts(_post)[7] as FestenaoBlockPart,
      );
      expect(block.kind, 'tip');
      expect(block.title, 'Bon à savoir');
      expect(block.icon, '💡');
      expect(block.body, 'Les inscriptions ouvrent en **septembre**.\n');
      var plain = FestenaoCalloutBlock.of(
        const FestenaoBlockPart('callout', attributes: {'title': 'true'}),
      );
      expect(plain.kind, 'note');
      expect(plain.title, isNull);
    });
  });

  group('media', () {
    test('references', () {
      expect(festenaoMediaImageUrl('abc'), 'media:abc');
      expect(festenaoMediaImageIdOf('media:abc'), 'abc');
      expect(festenaoMediaImageIdOf(' MEDIA:abc '), 'abc');
      expect(festenaoMediaImageIdOf('media:'), isNull);
      expect(festenaoMediaImageIdOf('media:a/b'), isNull);
      expect(festenaoMediaImageIdOf('https://example.org/a.png'), isNull);
      expect(festenaoMediaImageIdOf(null), isNull);
      expect(festenaoMediaFileIdOf('file:f1'), 'f1');
      expect(festenaoMediaFileIdOf('media:f1'), isNull);
    });

    test('the media images of a content, each once', () {
      expect(festenaoContentMediaImageIds(_post), [
        'img1',
        'img2',
        'img3',
        'img4',
      ]);
      expect(festenaoContentMediaImageIds('![a](media:x) ![b](media:x)'), [
        'x',
      ]);
      expect(festenaoContentMediaImageIds('No image'), isEmpty);
      expect(festenaoContentMediaImageIds(null), isEmpty);
    });

    test('images and links', () {
      expect(
        festenaoContentImagesOf('![](<media:x>) and ![b](https://e.org/b.png)'),
        [
          const FestenaoContentImage(url: 'media:x'),
          const FestenaoContentImage(url: 'https://e.org/b.png', alt: 'b'),
        ],
      );
      expect(festenaoContentLinksOf('![img](media:x) [a](https://e.org)'), [
        const FestenaoContentLink(label: 'a', url: 'https://e.org'),
      ]);
    });
  });

  group('flat markdown', () {
    test('a content without a block, unchanged', () {
      const text = '# Hello\n\nWorld ![x](media:y)';
      expect(festenaoContentFlatMarkdown(text), text);
    });

    test('each block as plain markdown', () {
      expect(
        festenaoContentFlatMarkdown(_post),
        "Le début de l'article.\n"
        '\n'
        '![La scène, samedi soir](media:img1)\n'
        '\n'
        '![Le public](media:img2 "Merci !")\n'
        '\n'
        'La suite, avec ![un plan](media:img3).\n'
        '\n'
        '![La plaquette](media:img4)\n'
        '\n'
        '## Nos activités {.display}\n'
        '\n'
        '🏀 Sport, 🎶 musique.\n'
        '\n'
        '[Télécharger la plaquette](https://example.org/plaquette.pdf)\n'
        '\n'
        '[Nous écrire](mailto:contact@example.org)\n'
        '\n'
        '**💡 Bon à savoir**\n'
        '\n'
        'Les inscriptions ouvrent en **septembre**.\n'
        '\n',
      );
    });
  });
}
