---
name: festenao-data-transfer-flutter
description: >-
  Use when a Flutter app (desktop above all: Linux, macOS, Windows) takes
  files, folders, images, links or text dropped, pasted or picked, with
  festenao_data_transfer_flutter: DataTransferDropTarget (desktop_drop,
  onDrop with a DataTransferContent, links dragged from a browser),
  DataTransferClipboardFlutter (pasteboard: an image copied, files copied
  in a file manager, text; Ctrl+V and Cmd+V outside the text fields,
  DataTransferClipboardReaders for tests; written: a text, an image as a
  PNG, wl-copy or xclip on Linux, DataTransferClipboardWriters for
  tests), DataTransferFilePickerFlutter
  (file_selector), DataTransferXFile and dataTransferContentFromDrop. The
  interfaces are festenao_data_transfer's.
---

# festenao_data_transfer_flutter: drop, paste and pick in Flutter

The Flutter versions of `festenao_data_transfer`: a drop target widget
(desktop_drop), the clipboard of the system, read and written
(pasteboard), and a file picker (file_selector). They give the pure Dart `DataTransferContent` and
`DataTransferFile`, so the code handling a transfer is the same as on the
web.

```dart
import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:festenao_data_transfer_flutter/data_transfer_flutter.dart';

final clipboard = DataTransferClipboardFlutter();

Widget build(BuildContext context) => DataTransferDropTarget(
  onDragEntered: () => setState(() => _dragging = true),
  onDragExited: () => setState(() => _dragging = false),
  onDrop: (content) => unawaited(_open(content)),
  child: content,
);
// initState: clipboard.onPaste.listen(_open);
```

## Guidelines

### Setup

* Not on pub.dev: git dependencies, the interfaces with it.
  ```yaml
  dependencies:
    festenao_data_transfer:
      git:
        url: https://github.com/tekaly/festenao
        path: packages/festenao_data_transfer
      version: ">=0.1.1"
    festenao_data_transfer_flutter:
      git:
        url: https://github.com/tekaly/festenao
        path: packages_flutter/festenao_data_transfer_flutter
      version: ">=0.1.1"
  ```
* It brings desktop_drop (0.8, with cross_file 0.3, the one
  file_selector takes), pasteboard and file_selector: their native parts
  build with the app (a GTK app on Linux).

### Drop: DataTransferDropTarget

* `DataTransferDropTarget(child:, onDrop:, onDragEntered:, onDragExited:,
  enabled:)`: `onDrop` gets the files (folders flagged, with their path;
  `expandFolders()` reads their files), the links (a link dragged from a
  browser: desktop_drop gives it as a file whose path is the url on Linux)
  and the text. desktop_drop calls `onDragExited` on a drop too.
* `dataTransferContentFromDrop(files, rawText:)` does the same for the
  `XFile`s of your own desktop_drop target.

### Paste: DataTransferClipboardFlutter

* `onPaste` follows Ctrl+V (Cmd+V on macOS) through `HardwareKeyboard`
  while the focus is not in a text field (`dataTransferFocusInTextField()`):
  a text field keeps its paste. The handler does not consume the key.
* `read()` (a Paste button): the image (`image.png`, its type read from
  its bytes), the files copied in a file manager (`file://` uris or paths;
  not on the web) and the text. Never throws.
* `DataTransferClipboardReaders(image:, files:, text:)` replaces the
  pasteboard readers (tests, a platform without pasteboard).
* `dispose()` removes the keyboard handler.

### Copy: the same clipboard, a DataTransferClipboardWriter

* `writeText(text)`: Flutter's `Clipboard`.
* `writeImage(bytes)`: the image made a PNG (Flutter decodes and
  encodes it), then:
  * Android, iOS, macOS, Windows: pasteboard. On Android, pasteboard
    shares a file: the app declares its `FileProvider`
    (`${applicationId}.provider`), see pasteboard's README.
  * Linux (pasteboard does not write images there): `wl-copy` under
    Wayland, else `xclip` under X11, started from an `Isolate.run`.
    Both leave a process serving the clipboard, its output sent to
    `/dev/null`.
  * The web: festenao_data_transfer_web's
    `DataTransferClipboardWriterWeb` (a `ClipboardItem`, the image
    coming later): call it from the tap, the read unawaited.
* `canWriteImage`: false on Linux without `wl-copy` or `xclip`, in a
  browser without `ClipboardItem`.
* A writer only needs no `dispose()` (no keyboard handler until
  `onPaste` is listened to).
* `DataTransferClipboardWriters(text:, image:, canWriteImage:)`
  replaces the platform writers (tests).

### Pick: DataTransferFilePickerFlutter

* `DataTransferFilePickerFlutter().pick(extensions: ['mp3'], multiple:
  true)`: file_selector's `openFiles` (`openFile` when not `multiple`),
  with the types and the macOS uniform type identifiers of the usual
  extensions. `openFiles:` and `openFile:` replace file_selector's in
  tests.
* A macOS sandboxed app needs the user selected files entitlement.

### Files: DataTransferXFile

* Wraps a cross_file `XFile`: `DataTransferXFile.path(path)` for a path
  of the computer; a folder (a `DropItemDirectory` or a folder on disk)
  lists its files with `listFiles()` (sorted, links not followed; empty on
  the web).

### Tests

* A drop: send the messages of desktop_drop's channel (`desktop_drop`:
  `updated` with a position, then `performOperation_linux` with the uri
  list and the position) through
  `tester.binding.defaultBinaryMessenger.handlePlatformMessage`.
* A paste: `DataTransferClipboardReaders` fakes, then
  `tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft)` and `keyV`.
  `pumpAndSettle` never settles with a focused text field (the cursor
  blinks): pump instead. Await `subscription.cancel()` through
  `tester.runAsync`.
* The shared code is tested with the memory versions of
  `festenao_data_transfer`.
