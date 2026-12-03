import 'package:festenao_content_blocks/festenao_content_blocks.dart';
import 'package:test/test.dart';

void main() {
  test('festenaoContentMediaFileIds', () {
    expect(festenaoContentMediaFileIds(null), isEmpty);
    expect(festenaoContentMediaFileIds('[Site](https://example.org)'), isEmpty);
    expect(
      festenaoContentMediaFileIds(
        'La [plaquette](file:f1) et ![une image](media:i1).\n\n'
        '::: buttons\n'
        '[Télécharger](file:f2){primary}\n'
        '[Encore](file:f1)\n'
        ':::\n',
      ),
      ['f1', 'f2'],
    );
    expect(festenaoMediaFileUrl('f1'), 'file:f1');
    expect(festenaoMediaFileIdOf(festenaoMediaFileUrl('f1')), 'f1');
  });

  test('file labels', () {
    expect(
      festenaoFileLabel(type: festenaoPdfType, size: 1234567),
      'PDF, 1,2 Mo',
    );
    expect(
      festenaoFileLabel(type: festenaoPdfType, size: 1234567, lang: 'en'),
      'PDF, 1.2 MB',
    );
    expect(festenaoFileLabel(path: 'ab/cd/x_plaquette.docx'), 'DOCX');
    expect(festenaoFileLabel(size: 850400), '850 ko');
    expect(festenaoFileLabel(), isNull);
    expect(festenaoFileSizeText(999), '999 o');
    expect(festenaoFileSizeText(999600), '1 Mo');
    expect(festenaoFileSizeText(10 * 1000 * 1000), '10 Mo');
    expect(festenaoFileSizeText(2000000), '2 Mo');
  });

  test('festenaoContentResolveFileLinks', () {
    FestenaoContentFile? resolve(String fileId) => fileId == 'f1'
        ? const FestenaoContentFile(
            url: 'https://example.org/a b.pdf',
            label: 'PDF, 1,2 Mo',
          )
        : null;
    expect(
      festenaoContentResolveFileLinks(
        'La [plaquette](file:f1 "2026") et [rien](FILE:missing).\n'
        '```\n[code](file:f1)\n```\n'
        '![image](file:f1)\n',
        resolve,
      ),
      'La [plaquette](<https://example.org/a b.pdf> "2026") (PDF, 1,2 Mo) '
      'et rien.\n'
      '```\n[code](file:f1)\n```\n'
      '![image](file:f1)\n',
    );
    const plain = 'Rien [ici](https://example.org).';
    expect(
      identical(festenaoContentResolveFileLinks(plain, resolve), plain),
      true,
    );
    expect(festenaoContentResolveFileLinks('[a](file:f1)', null), 'a');
  });
}
