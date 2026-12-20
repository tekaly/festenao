---
name: festenao-data-transfer
description: >-
  Use when a Dart app (Flutter, jaspr, funi, a plain web page) takes files,
  folders, images, links or text dropped, pasted or picked, through the
  pure Dart interfaces of festenao_data_transfer: DataTransferContent
  (files, text, uris, links, images, filesWithExtension, expandFolders),
  DataTransferFile (name, path, mimeType, isDirectory, isImage, listFiles,
  readAsBytes, fromBytes), DataTransferClipboard (read, onPaste),
  DataTransferClipboardWriter (writeText, writeImage as a PNG,
  canWriteImage),
  DataTransferDropZone (onDrop, onDragging), DataTransferFilePicker
  (pick), their memory versions for tests, the mime type helpers
  (dataTransferMimeTypeFromName, dataTransferMimeTypeFromBytes) and
  dataTransferParseUriList. The platform versions:
  festenao_data_transfer_flutter and festenao_data_transfer_web.
---

# festenao_data_transfer: drop, paste and pick, in pure Dart

What a drop, a paste or a file picker gives, as one model, and the
clipboard, the drop zone and the file picker as interfaces. Shared code
(a funi app, a controller) depends on this package only; each platform
gives its implementation:

* `festenao_data_transfer_flutter`: a drop target widget (desktop_drop),
  the clipboard of the system (pasteboard), file_selector's picker;
* `festenao_data_transfer_web` (package:web): the paste events and
  `navigator.clipboard` of a page, a drop zone on an element, a file input.

```dart
import 'package:festenao_data_transfer/data_transfer.dart';

/// Opens the MP3 files of a drop or a paste, folders included.
Future<void> onTransfer(DataTransferContent content) async {
  var files = await content.expandFolders();
  for (var file in files.where((file) => file.name.endsWith('.mp3'))) {
    var bytes = await file.readAsBytes();
    // ...
  }
  for (var link in content.links) {
    // A link dragged from a page, or pasted as text.
  }
}
```

## Guidelines

### Setup

* Not on pub.dev: a git dependency.
  ```yaml
  dependencies:
    festenao_data_transfer:
      git:
        url: https://github.com/tekaly/festenao
        path: packages/festenao_data_transfer
      version: ">=0.1.0"
  ```
* `import 'package:festenao_data_transfer/data_transfer.dart';`. No
  dependency: it runs on the VM, in a browser, in Flutter.

### What was transferred: DataTransferContent

* `files` (in the order of the platform, folders flagged
  `isDirectory`), `text` (null when none), `uris` (the `text/uri-list`
  links of a drop: a link dragged from a page). `isEmpty`,
  `DataTransferContent.empty`.
* `links`: the `uris`, else the http and https links of the lines of
  `text` (a link pasted as text), deduplicated.
* `images`: the image files. `filesWithExtension(['mp3'])`: the files of
  these extensions (lower case, no dot), folders excluded.
* `expandFolders()`: the files, each folder replaced by the files it holds
  (sub folders included, sorted by path). What a drop of files and
  folders opens.

### A file: DataTransferFile

* `name` (no folder; `image.png` for an image of the clipboard), `path`
  (null on the web and for bytes), `mimeType` (else from the name), `isImage`,
  `isDirectory`, `length()`, `readAsBytes()` (throws for a folder),
  `listFiles()` (a folder's files; empty for a file or where the platform
  cannot read it).
* `DataTransferFile.fromBytes(bytes, name:, mimeType:)`: a file in memory
  (tests, an image of the clipboard); its type from the name, else from
  the bytes.
* An implementation extends `DataTransferFile` (an `XFile` of cross_file, a
  `File` of the browser, a funi `XFile`): `name`, `mimeType`, `length`,
  `readAsBytes`, and `isDirectory` and `listFiles` for a folder.

### The clipboard: DataTransferClipboard

* `onPaste`: what the user pastes (Ctrl+V, Cmd+V, a Paste menu) while the
  focus is not in a text field (a text field keeps its own paste); a
  broadcast stream, listened to only while it has listeners.
* `read()`: what the clipboard holds now, for a Paste button. Never
  throws: `DataTransferContent.empty` when the platform refuses (a browser
  asks the user, or does not read images).
* `dispose()` stops listening. The owner of the clipboard disposes of it
  (a runner app), not the widgets listening to it.

### Writing the clipboard: DataTransferClipboardWriter

A separate interface, implemented by the clipboards of the platforms
(`DataTransferClipboardFlutter`, `DataTransferClipboardWeb`, also
`DataTransferClipboardWriterWeb` alone) and the memory one.

* `writeText(text)`.
* `writeImage(Future<Uint8List> bytes)`: the image as a PNG (any image
  the platform decodes), so that it pastes as an image in a chat or a
  document. Pass the read of the image unawaited, from the tap itself:
  a browser writes the clipboard during a user action only, and Safari
  keeps that action for a write started at once whose content comes
  later. Throws when not written (refused, not an image, the read
  failed).
* `canWriteImage`: false where the platform cannot (a browser without
  `ClipboardItem`, Linux without `wl-copy` or `xclip`): offer to save
  the image instead.

```dart
if (writer.canWriteImage) {
  // No await before: the read goes along with the write.
  await writer.writeImage(file.readAsBytes());
}
```

### The drop zone: DataTransferDropZone

* `onDrop` (never empty) and `onDragging` (true when a drag enters, false
  when it leaves or is dropped, before the drop): broadcast streams,
  synchronous, in the order of the events.
* The web gives one for an element or the whole page
  (`DataTransferDropZoneWeb`). Flutter has a widget instead
  (`DataTransferDropTarget`): a shared app takes an optional zone and uses
  its own drop target (a funi `DropTarget`) without one.

### The file picker: DataTransferFilePicker

* `pick(extensions: ['mp3'], multiple: true)`: the files chosen, empty
  when cancelled. A browser opens its dialog from a tap only: call it from
  one.

### Tests

* `DataTransferClipboardMemory(content:, canWriteImage:)`: `read()`
  answers `content`, `paste([content])` sends a paste; `writeText` and
  `writeImage` replace `content` (an image as a file `image.<ext>`, its
  bytes as given), `canWriteImage: false` refuses images.
* `DataTransferDropZoneMemory`: `drag(true)`, `drop(content)` (the drag
  ends first).
* `DataTransferFilePickerMemory`: `toPick` (the answers, first first),
  `requests` (what it was asked).

### Types

* `dataTransferMimeTypeFromName('a.mp3')` (`audio/mpeg`),
  `dataTransferMimeTypeFromBytes(bytes)` (jpeg, png, gif, webp, bmp, pdf,
  zip, MP3 with an ID3 tag or a frame sync), `dataTransferExtensionFromMimeType`,
  `dataTransferFileExtension(name)`, `dataTransferIsImageMimeType`.
* `dataTransferParseUriList(text, windows:)`: the `file:` paths and the
  other links of a `text/uri-list` (comments skipped).
