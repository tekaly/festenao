import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:festenao_data_transfer_flutter/data_transfer_flutter.dart';
import 'package:festenao_data_transfer_flutter/src/clipboard_writer_io.dart'
    show clipboardImagePng, linuxClipboardImageScript;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 1, 2]);

/// [parts] joined as the host does (a folder listed gives `\` on Windows).
String _join(List<String> parts) => parts.join(Platform.pathSeparator);

/// Sends [method] of desktop_drop's channel as the platform does.
Future<void> _dropEvent(
  WidgetTester tester,
  String method,
  Object? arguments,
) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'desktop_drop',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}

void main() {
  group('drop content', () {
    test('files, folders, links', () async {
      var folder = Directory.systemTemp.createTempSync('data_transfer');
      addTearDown(() => folder.deleteSync(recursive: true));
      var mp3 = File(_join([folder.path, 'a.mp3']))
        ..writeAsBytesSync([1, 2, 3]);
      var content = dataTransferContentFromDrop([
        XFile(mp3.path),
        XFile(folder.path),
        XFile('https://example.com/b.mp3'),
      ]);
      expect(content.files.map((file) => file.name), [
        'a.mp3',
        folder.path.split(Platform.pathSeparator).last,
      ]);
      var file = content.files.first;
      expect(file.path, mp3.path);
      expect(file.mimeType, 'audio/mpeg');
      expect(file.isDirectory, isFalse);
      expect(await file.readAsBytes(), [1, 2, 3]);
      expect(content.files.last.isDirectory, isTrue);
      expect(content.files.last.readAsBytes, throwsStateError);
      expect(content.uris, [Uri.parse('https://example.com/b.mp3')]);
      expect(content.text, isNull);

      // The folder replaced by its files, sub folders included.
      Directory(_join([folder.path, 'sub'])).createSync();
      File(_join([folder.path, 'sub', 'c.mp3'])).writeAsBytesSync([4]);
      expect((await content.expandFolders()).map((file) => file.path), [
        mp3.path,
        mp3.path,
        _join([folder.path, 'sub', 'c.mp3']),
      ]);
      expect(await file.listFiles(), isEmpty);
      // A Windows path written with /: the last part only, on every host.
      expect(DataTransferXFile.path('C:/Music/a b.mp3').name, 'a b.mp3');
    });

    test('raw text', () {
      // Linux: the uri list of the files dropped, not a text.
      var files = dataTransferContentFromDrop([
        XFile('/m/a.mp3'),
      ], rawText: 'file:///m/a.mp3\r\nhttps://a.com/x\r\n');
      expect(files.text, isNull);
      expect(files.uris, [Uri.parse('https://a.com/x')]);
      var text = dataTransferContentFromDrop([], rawText: 'Some words');
      expect(text.text, 'Some words');
      expect(text.files, isEmpty);
    });
  });

  testWidgets('drop target (Linux channel)', (tester) async {
    var dropped = <DataTransferContent>[];
    var events = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DataTransferDropTarget(
          onDragEntered: () => events.add('entered'),
          onDragExited: () => events.add('exited'),
          onDrop: dropped.add,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _dropEvent(tester, 'updated', [10.0, 10.0]);
    await _dropEvent(tester, 'performOperation_linux', [
      'file:///music/My%20Song.mp3\r\n',
      [10.0, 10.0],
    ]);
    expect(events, ['entered', 'exited']);
    expect(dropped, hasLength(1));
    // desktop_drop turns the uri into a path of the host.
    expect(
      dropped.first.files.single.path,
      Uri.parse('file:///music/My%20Song.mp3').toFilePath(),
    );
    expect(dropped.first.files.single.name, 'My Song.mp3');
    expect(dropped.first.text, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  test('file picker', () async {
    var asked = <String>[];
    var picker = DataTransferFilePickerFlutter(
      openFiles: ({acceptedTypeGroups = const []}) async {
        var group = acceptedTypeGroups.single;
        asked.add(
          'files ${group.extensions} ${group.mimeTypes} '
          '${group.uniformTypeIdentifiers}',
        );
        // A path, as file_selector on desktop (cross_file names a file
        // from its path on the VM).
        return [XFile.fromData(Uint8List(2), path: '/m/a.mp3')];
      },
      openFile: ({acceptedTypeGroups = const []}) async {
        asked.add('file ${acceptedTypeGroups.length}');
        return null;
      },
    );
    var files = await picker.pick(extensions: ['mp3']);
    expect(files.single.name, 'a.mp3');
    expect(await files.single.readAsBytes(), hasLength(2));
    expect(await picker.pick(multiple: false), isEmpty);
    expect(asked, ['files [mp3] [audio/mpeg] [public.mp3]', 'file 0']);
  });

  group('clipboard', () {
    test('read', () async {
      var clipboard = DataTransferClipboardFlutter(
        readers: DataTransferClipboardReaders(
          image: () async => _png,
          files: () async => ['file:///m/a%20b.mp3', '/m/c.jpg'],
          text: () async => 'https://a.com/x.mp3',
        ),
      );
      var content = await clipboard.read();
      expect(content.files.map((file) => file.name), [
        'image.png',
        'a b.mp3',
        'c.jpg',
      ]);
      expect(content.files.first.mimeType, 'image/png');
      expect(content.files[1].path, '/m/a b.mp3');
      expect(content.images.map((file) => file.name), ['image.png', 'c.jpg']);
      expect(content.links, [Uri.parse('https://a.com/x.mp3')]);
    });

    test('read failures', () async {
      var clipboard = DataTransferClipboardFlutter(
        readers: DataTransferClipboardReaders(
          image: () async => throw StateError('none'),
          files: () async => throw StateError('none'),
          text: () async => '',
        ),
      );
      expect((await clipboard.read()).isEmpty, isTrue);
    });

    testWidgets('Ctrl+V outside the text fields', (tester) async {
      var clipboard = DataTransferClipboardFlutter(
        readers: DataTransferClipboardReaders(
          image: () async => _png,
          files: () async => const [],
          text: () async => null,
        ),
      );
      var pasted = <DataTransferContent>[];
      var subscription = clipboard.onPaste.listen(pasted.add);
      var fieldFocus = FocusNode();
      var buttonFocus = FocusNode();
      addTearDown(fieldFocus.dispose);
      addTearDown(buttonFocus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: fieldFocus),
                TextButton(
                  focusNode: buttonFocus,
                  onPressed: () {},
                  child: const Text('button'),
                ),
              ],
            ),
          ),
        ),
      );
      Future<void> ctrlV() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        // No pumpAndSettle: the cursor of the text field blinks.
        await tester.pump();
        await tester.pump();
      }

      fieldFocus.requestFocus();
      await tester.pump();
      await ctrlV();
      expect(pasted, isEmpty);

      buttonFocus.requestFocus();
      await tester.pump();
      await ctrlV();
      expect(pasted, hasLength(1));
      expect(pasted.single.images.single.name, 'image.png');

      // V alone pastes nothing.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.pump();
      await tester.pump();
      expect(pasted, hasLength(1));

      // cancel answers a future of the root zone: not in the fake async one.
      await tester.runAsync(subscription.cancel);
      clipboard.dispose();
    });

    test('written: the writers given', () async {
      var texts = <String>[];
      var images = <Uint8List>[];
      DataTransferClipboardWriter clipboard = DataTransferClipboardFlutter(
        writers: DataTransferClipboardWriters(
          text: (text) async => texts.add(text),
          image: (bytes) async => images.add(await bytes),
          canWriteImage: () => true,
        ),
      );
      await clipboard.writeText('copied');
      await clipboard.writeImage(Future.value(_png));
      expect(texts, ['copied']);
      expect(images, [_png]);
      expect(clipboard.canWriteImage, isTrue);
      expect(
        DataTransferClipboardFlutter(
          writers: DataTransferClipboardWriters(canWriteImage: () => false),
        ).canWriteImage,
        isFalse,
      );
    });

    test('Linux: wl-copy under Wayland, else xclip under X11', () {
      String? Function(String) found(List<String> commands) =>
          (command) => commands.contains(command) ? '/usr/bin/$command' : null;
      var wayland = {'WAYLAND_DISPLAY': 'wayland-0', 'DISPLAY': ':0'};
      expect(
        linuxClipboardImageScript(
          environment: wayland,
          which: found(['wl-copy', 'xclip']),
        ),
        startsWith('exec wl-copy --type image/png < "\$1" '),
      );
      // XWayland: xclip still reaches the clipboard.
      expect(
        linuxClipboardImageScript(
          environment: wayland,
          which: found(['xclip']),
        ),
        startsWith('exec xclip -selection clipboard -t image/png -i "\$1" '),
      );
      expect(
        linuxClipboardImageScript(
          environment: {'DISPLAY': ':0'},
          which: found(['wl-copy']),
        ),
        isNull,
      );
      expect(
        linuxClipboardImageScript(environment: {}, which: found(['xclip'])),
        isNull,
      );
      // The output away from our pipes, the process left serving.
      expect(
        linuxClipboardImageScript(
          environment: wayland,
          which: found(['wl-copy']),
        ),
        endsWith('> /dev/null 2>&1'),
      );
    });

    testWidgets('an image made a PNG', (tester) async {
      // A GIF of 1 x 1 pixel.
      var gif = Uint8List.fromList([
        ...'GIF89a'.codeUnits,
        1, 0, 1, 0, 0x80, 0, 0, 0xFF, 0xFF, 0xFF, 0, 0, 0, //
        0x2C, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 2, 0x44, 1, 0, 0x3B,
      ]);
      await tester.runAsync(() async {
        var png = await clipboardImagePng(gif);
        expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
        expect(dataTransferMimeTypeFromBytes(png), 'image/png');
        expect(identical(await clipboardImagePng(png), png), isTrue);
        await expectLater(
          clipboardImagePng(Uint8List.fromList('hello'.codeUnits)),
          throwsArgumentError,
        );
      });
    });
  });
}
