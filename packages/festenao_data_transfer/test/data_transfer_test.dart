import 'dart:typed_data';

import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:test/test.dart';

Uint8List _bytes(List<int> list) => Uint8List.fromList(list);

void main() {
  group('mime type', () {
    test('from name', () {
      expect(dataTransferMimeTypeFromName('Song.MP3'), 'audio/mpeg');
      expect(dataTransferMimeTypeFromName('/a/b/cover.jpeg'), 'image/jpeg');
      expect(dataTransferMimeTypeFromName(r'C:\a\b.png'), 'image/png');
      expect(dataTransferMimeTypeFromName('README'), isNull);
      expect(dataTransferMimeTypeFromName('.hidden'), isNull);
      expect(dataTransferMimeTypeFromName('a.unknown'), isNull);
      expect(dataTransferFileExtension('a.b/c'), isNull);
      expect(dataTransferFileExtension('dot.'), isNull);
    });

    test('extension from mime type', () {
      expect(dataTransferExtensionFromMimeType('image/jpeg'), 'jpg');
      expect(dataTransferExtensionFromMimeType('image/png'), 'png');
      expect(dataTransferExtensionFromMimeType('audio/mpeg'), 'mp3');
      expect(dataTransferExtensionFromMimeType('x/y'), isNull);
    });

    test('from bytes', () {
      expect(
        dataTransferMimeTypeFromBytes(_bytes([0xFF, 0xD8, 0xFF, 0xE0])),
        'image/jpeg',
      );
      expect(
        dataTransferMimeTypeFromBytes(
          _bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        ),
        'image/png',
      );
      expect(
        dataTransferMimeTypeFromBytes(_bytes('GIF89a'.codeUnits)),
        'image/gif',
      );
      expect(
        dataTransferMimeTypeFromBytes(
          _bytes('RIFF\x00\x00\x00\x00WEBPVP8 '.codeUnits),
        ),
        'image/webp',
      );
      expect(
        dataTransferMimeTypeFromBytes(_bytes('ID3\x04\x00'.codeUnits)),
        'audio/mpeg',
      );
      // MPEG 1 layer III frame.
      expect(
        dataTransferMimeTypeFromBytes(_bytes([0xFF, 0xFB, 0x90, 0x00])),
        'audio/mpeg',
      );
      // Reserved layer.
      expect(dataTransferMimeTypeFromBytes(_bytes([0xFF, 0xF9])), isNull);
      expect(
        dataTransferMimeTypeFromBytes(_bytes('%PDF-1.7'.codeUnits)),
        'application/pdf',
      );
      expect(dataTransferMimeTypeFromBytes(_bytes([1, 2, 3])), isNull);
      expect(dataTransferMimeTypeFromBytes(Uint8List(0)), isNull);
    });
  });

  group('file', () {
    test('from bytes', () async {
      var png = DataTransferFile.fromBytes(
        _bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
      );
      expect(png.name, '');
      expect(png.mimeType, 'image/png');
      expect(png.isImage, isTrue);
      expect(png.path, isNull);
      expect(png.isDirectory, isFalse);
      expect(await png.length(), 8);

      var named = DataTransferFile.fromBytes(_bytes([1, 2]), name: 'a.mp3');
      expect(named.mimeType, 'audio/mpeg');
      expect(named.isImage, isFalse);
      expect(await named.readAsBytes(), [1, 2]);

      var typed = DataTransferFile.fromBytes(
        _bytes([1]),
        name: 'x',
        mimeType: 'image/webp',
      );
      expect(typed.isImage, isTrue);
      expect(typed.toString(), 'DataTransferFile(x, image/webp)');
    });
  });

  group('content', () {
    test('empty', () {
      expect(DataTransferContent.empty.isEmpty, isTrue);
      expect(const DataTransferContent(text: '').isEmpty, isTrue);
      expect(const DataTransferContent(text: 'a').isEmpty, isFalse);
    });

    test('images and extensions', () {
      var mp3 = DataTransferFile.fromBytes(_bytes([1]), name: 'A.MP3');
      var jpg = DataTransferFile.fromBytes(_bytes([1]), name: 'c.jpg');
      var content = DataTransferContent(files: [mp3, jpg]);
      expect(content.images, [jpg]);
      expect(content.filesWithExtension(['mp3']), [mp3]);
      expect(content.filesWithExtension(['MP3', 'jpg']), [mp3, jpg]);
      expect(content.isEmpty, isFalse);
    });

    test('links', () {
      expect(
        DataTransferContent(
          uris: [
            Uri.parse('https://a.com/x.mp3'),
            Uri.parse('mailto:a@b.c'),
            Uri.parse('https://a.com/x.mp3'),
          ],
          text: 'https://ignored.com',
        ).links,
        [Uri.parse('https://a.com/x.mp3')],
      );
      expect(
        const DataTransferContent(
          text: ' https://a.com/1.mp3 \nhttp://b.org/2.mp3\nnot a link\n',
        ).links,
        [Uri.parse('https://a.com/1.mp3'), Uri.parse('http://b.org/2.mp3')],
      );
      expect(
        const DataTransferContent(text: 'see https://a.com/1.mp3').links,
        isEmpty,
      );
      expect(const DataTransferContent(text: 'https://').links, isEmpty);
    });

    test('uri list', () {
      var parsed = dataTransferParseUriList(
        '# comment\r\nfile:///home/me/My%20Song.mp3\r\n'
        'https://a.com/b.mp3\n\n',
      );
      expect(parsed.paths, ['/home/me/My Song.mp3']);
      expect(parsed.uris, [Uri.parse('https://a.com/b.mp3')]);
      expect(
        dataTransferParseUriList('file:///C:/Music/a.mp3', windows: true).paths,
        [r'C:\Music\a.mp3'],
      );
      // A file with no path here does not lose the other ones.
      parsed = dataTransferParseUriList(
        'file:///home/me/a.mp3\nfile://nas/music/b.mp3\n'
        'file:///home/me/c#1.mp3\nfile:///home/me/d%231.mp3\n',
      );
      expect(parsed.paths, ['/home/me/a.mp3', '/home/me/d#1.mp3']);
      expect(parsed.uris, isEmpty);
    });
  });

  group('clipboard', () {
    test('memory', () async {
      var clipboard = DataTransferClipboardMemory();
      expect((await clipboard.read()).isEmpty, isTrue);
      clipboard.content = const DataTransferContent(text: 'hello');
      expect((await clipboard.read()).text, 'hello');

      var pasted = <DataTransferContent>[];
      var subscription = clipboard.onPaste.listen(pasted.add);
      clipboard.paste();
      clipboard.paste(const DataTransferContent(text: 'other'));
      await Future<void>.delayed(Duration.zero);
      expect(pasted.map((content) => content.text), ['hello', 'other']);
      await subscription.cancel();
      clipboard.dispose();
    });

    test('memory written: a text, an image, read back', () async {
      DataTransferClipboardWriter clipboard = DataTransferClipboardMemory();
      var memory = clipboard as DataTransferClipboardMemory;
      await clipboard.writeText('copied');
      expect((await memory.read()).text, 'copied');

      expect(clipboard.canWriteImage, isTrue);
      var jpeg = _bytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
      await clipboard.writeImage(Future.value(jpeg));
      var read = await memory.read();
      expect(read.text, isNull);
      expect(read.images.single.name, 'image.jpg');
      expect(read.images.single.mimeType, 'image/jpeg');
      expect(await read.images.single.readAsBytes(), jpeg);

      // Not an image, a failed read: the clipboard keeps the image.
      await expectLater(
        clipboard.writeImage(Future.value(_bytes('hello'.codeUnits))),
        throwsArgumentError,
      );
      await expectLater(
        clipboard.writeImage(Future.error(StateError('missing'))),
        throwsStateError,
      );
      expect((await memory.read()).images.single.name, 'image.jpg');
    });

    test('memory without images', () async {
      var clipboard = DataTransferClipboardMemory(canWriteImage: false);
      var png = _bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      await expectLater(
        clipboard.writeImage(Future.value(png)),
        throwsUnsupportedError,
      );
      expect((await clipboard.read()).isEmpty, isTrue);
    });
  });

  group('folders', () {
    test('expandFolders', () async {
      var a = DataTransferFile.fromBytes(Uint8List(1), name: 'a.mp3');
      var b = DataTransferFile.fromBytes(Uint8List(2), name: 'b.mp3');
      var c = DataTransferFile.fromBytes(Uint8List(3), name: 'c.png');
      var content = DataTransferContent(
        files: [
          a,
          _Folder([b, c]),
        ],
      );
      expect((await content.expandFolders()).map((file) => file.name), [
        'a.mp3',
        'b.mp3',
        'c.png',
      ]);
      expect(await a.listFiles(), isEmpty);
    });
  });

  group('drop zone', () {
    test('memory', () async {
      var zone = DataTransferDropZoneMemory();
      var events = <Object>[];
      var subscriptions = [
        zone.onDragging.listen(events.add),
        zone.onDrop.listen((content) => events.add(content.text!)),
      ];
      zone.drag(true);
      zone.drag(true);
      zone.drop(const DataTransferContent(text: 'dropped'));
      zone.drop(DataTransferContent.empty);
      zone.drag(true);
      zone.drag(false);
      await Future<void>.delayed(Duration.zero);
      expect(events, [true, false, 'dropped', true, false]);
      for (var subscription in subscriptions) {
        await subscription.cancel();
      }
      zone.dispose();
    });
  });

  group('file picker', () {
    test('memory', () async {
      var picker = DataTransferFilePickerMemory();
      var file = DataTransferFile.fromBytes(Uint8List(1), name: 'a.mp3');
      picker.toPick.add([file]);
      expect(await picker.pick(extensions: ['mp3']), [file]);
      expect(await picker.pick(multiple: false), isEmpty);
      expect(picker.requests.map((request) => request.extensions), [
        ['mp3'],
        isEmpty,
      ]);
      expect(picker.requests.map((request) => request.multiple), [true, false]);
    });
  });
}

/// A folder holding [files].
class _Folder extends DataTransferFile {
  _Folder(this._files);

  final List<DataTransferFile> _files;

  @override
  String get name => 'folder';

  @override
  String? get mimeType => null;

  @override
  bool get isDirectory => true;

  @override
  Future<List<DataTransferFile>> listFiles() async => _files;

  @override
  Future<int> length() async => 0;

  @override
  Future<Uint8List> readAsBytes() => throw StateError('a folder');
}
