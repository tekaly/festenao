@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:festenao_data_transfer_web/data_transfer_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

web.File _file(List<int> bytes, String name, {String type = ''}) => web.File(
  <web.BlobPart>[Uint8List.fromList(bytes).toJS].toJS,
  name,
  web.FilePropertyBag(type: type),
);

web.DataTransfer _dataTransfer({
  List<web.File> files = const [],
  String? text,
  String? uriList,
}) {
  var data = web.DataTransfer();
  for (var file in files) {
    data.items.add(file);
  }
  if (text != null) {
    data.setData('text/plain', text);
  }
  if (uriList != null) {
    data.setData('text/uri-list', uriList);
  }
  return data;
}

void _paste(web.EventTarget target, web.DataTransfer data) {
  target.dispatchEvent(
    web.ClipboardEvent(
      'paste',
      web.ClipboardEventInit(clipboardData: data, bubbles: true),
    ),
  );
}

void _drag(web.EventTarget target, String type, [web.DataTransfer? data]) {
  target.dispatchEvent(
    web.DragEvent(
      type,
      web.DragEventInit(dataTransfer: data, bubbles: true, cancelable: true),
    ),
  );
}

void main() {
  test('content of a DataTransfer', () async {
    var content = dataTransferContentFromBrowser(
      _dataTransfer(
        files: [
          _file([1, 2, 3], 'a.mp3', type: 'audio/mpeg'),
          _file([4], 'b.jpg'),
        ],
        text: 'https://a.com/x.mp3',
        uriList: '# from a page\r\nhttps://a.com/x.mp3\r\n',
      ),
    );
    expect(content.files.map((file) => file.name), ['a.mp3', 'b.jpg']);
    expect(content.files.first.mimeType, 'audio/mpeg');
    // No type given: from the name.
    expect(content.files.last.mimeType, 'image/jpeg');
    expect(content.images.single.name, 'b.jpg');
    expect(await content.files.first.readAsBytes(), [1, 2, 3]);
    expect(await content.files.first.length(), 3);
    expect(content.uris, [Uri.parse('https://a.com/x.mp3')]);
    expect(content.links, [Uri.parse('https://a.com/x.mp3')]);
    expect(dataTransferContentFromBrowser(null).isEmpty, isTrue);
  });

  test('paste events', () async {
    var textArea = web.HTMLTextAreaElement();
    web.document.body!.append(textArea);
    addTearDown(() => textArea.remove());
    var clipboard = DataTransferClipboardWeb();
    var pasted = <DataTransferContent>[];
    var subscription = clipboard.onPaste.listen(pasted.add);

    _paste(
      web.document.body!,
      _dataTransfer(
        files: [
          _file([1], 'a.png'),
        ],
      ),
    );
    // Text in a text field: the field's.
    _paste(textArea, _dataTransfer(text: 'hello'));
    // A file in a text field: ours.
    _paste(
      textArea,
      _dataTransfer(
        files: [
          _file([2], 'b.mp3'),
        ],
      ),
    );
    _paste(web.document.body!, _dataTransfer(text: 'https://a.com/c.mp3'));
    // The cells of a spreadsheet in a text field, their picture too: the
    // field's.
    _paste(
      textArea,
      _dataTransfer(
        files: [
          _file([3], 'image.png'),
        ],
        text: 'a\tb',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(pasted, hasLength(3));
    expect(pasted[0].files.single.name, 'a.png');
    expect(pasted[1].files.single.name, 'b.mp3');
    expect(pasted[2].links, [Uri.parse('https://a.com/c.mp3')]);

    await subscription.cancel();
    _paste(web.document.body!, _dataTransfer(text: 'not listened'));
    await Future<void>.delayed(Duration.zero);
    expect(pasted, hasLength(3));
    clipboard.dispose();
  });

  test('read never throws', () async {
    // Headless and not focused: refused, empty or the text.
    var content = await DataTransferClipboardWeb().read().timeout(
      const Duration(seconds: 10),
    );
    expect(content, isA<DataTransferContent>());
  });

  group('clipboard writer', () {
    const writer = DataTransferClipboardWriterWeb();
    final pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

    /// An image of 3 x 2 pixels encoded by the browser as [type].
    Future<Uint8List> canvasImage(String type) async {
      var canvas = web.OffscreenCanvas(3, 2);
      (canvas.getContext('2d')! as web.OffscreenCanvasRenderingContext2D)
        ..fillStyle = 'red'.toJS
        ..fillRect(0, 0, 3, 2);
      var blob = await canvas
          .convertToBlob(web.ImageEncodeOptions(type: type))
          .toDart;
      return (await blob.arrayBuffer().toDart).toDart.asUint8List();
    }

    test('images in this browser', () {
      expect(writer.canWriteImage, isTrue);
      expect(DataTransferClipboardWeb().canWriteImage, isTrue);
    });

    test('a JPEG made a PNG, a PNG kept', () async {
      var jpeg = await canvasImage('image/jpeg');
      expect(dataTransferMimeTypeFromBytes(jpeg), 'image/jpeg');
      var png = await dataTransferWebImageToPng(jpeg);
      expect(png.sublist(0, 8), pngSignature);
      var bitmap = await web.window
          .createImageBitmap(
            web.Blob(
              <web.BlobPart>[png.toJS].toJS,
              web.BlobPropertyBag(type: 'image/png'),
            ),
          )
          .toDart;
      expect([bitmap.width, bitmap.height], [3, 2]);
      bitmap.close();

      expect(identical(await dataTransferWebImageToPng(png), png), isTrue);
      await expectLater(
        dataTransferWebImageToPng(Uint8List.fromList('hello'.codeUnits)),
        throwsArgumentError,
      );
    });

    test('an image that fails: its own error', () async {
      // Headless and not focused, the write itself is refused too: the
      // error is the image's.
      await expectLater(
        writer
            .writeImage(Future.error(StateError('missing')))
            .timeout(const Duration(seconds: 10)),
        throwsStateError,
      );
      await expectLater(
        writer
            .writeImage(Future.value(Uint8List.fromList('hello'.codeUnits)))
            .timeout(const Duration(seconds: 10)),
        throwsArgumentError,
      );
    });
  });

  test('drop zone', () async {
    var zone = web.HTMLDivElement();
    var child = web.HTMLDivElement();
    zone.append(child);
    web.document.body!.append(zone);
    addTearDown(() => zone.remove());
    var events = <String>[];
    var dropped = <DataTransferContent>[];
    var dropZone = DataTransferDropZoneWeb(zone);
    dropZone.onDrop.listen(dropped.add);
    dropZone.onDragging.listen(
      (dragging) => events.add(dragging ? 'entered' : 'exited'),
    );
    _drag(zone, 'dragenter');
    // Entering a child before leaving the zone: still in.
    _drag(child, 'dragenter');
    _drag(zone, 'dragleave');
    expect(events, ['entered']);
    var drop = web.DragEvent(
      'drop',
      web.DragEventInit(
        dataTransfer: _dataTransfer(
          files: [
            _file([1], 'song.mp3'),
          ],
        ),
        bubbles: true,
        cancelable: true,
      ),
    );
    child.dispatchEvent(drop);
    expect(drop.defaultPrevented, isTrue);
    expect(events, ['entered', 'exited']);
    expect(dropped.single.files.single.name, 'song.mp3');
    // A file: nothing to list.
    expect(await dropped.single.files.single.listFiles(), isEmpty);

    // Left without a drop.
    _drag(zone, 'dragenter');
    _drag(zone, 'dragleave');
    expect(events, ['entered', 'exited', 'entered', 'exited']);

    dropZone.dispose();
    _drag(zone, 'dragenter');
    expect(events, hasLength(4));
  });

  group('file picker', () {
    web.HTMLInputElement input() =>
        web.document.querySelector('input[type=file]')! as web.HTMLInputElement;

    test('cancel', () async {
      var picked = const DataTransferFilePickerWeb().pick(
        extensions: ['mp3'],
        multiple: false,
      );
      var element = input();
      expect(element.accept, '.mp3,audio/mpeg');
      expect(element.multiple, isFalse);
      element.dispatchEvent(web.Event('cancel'));
      expect(await picked, isEmpty);
      expect(web.document.querySelector('input[type=file]'), isNull);
    });

    test('files chosen', () async {
      var picked = const DataTransferFilePickerWeb().pick();
      var element = input();
      expect(element.accept, isEmpty);
      expect(element.multiple, isTrue);
      element.files = _dataTransfer(
        files: [
          _file([1], 'a.mp3'),
          _file([2, 3], 'b.mp3'),
        ],
      ).files;
      element.dispatchEvent(web.Event('change'));
      var files = await picked;
      expect(files.map((file) => file.name), ['a.mp3', 'b.mp3']);
      expect(await files.last.readAsBytes(), [2, 3]);
      expect(web.document.querySelector('input[type=file]'), isNull);
    });
  });
}
