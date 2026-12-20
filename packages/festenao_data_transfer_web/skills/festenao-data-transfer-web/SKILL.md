---
name: festenao-data-transfer-web
description: >-
  Use when a web page (jaspr, a funi app run by jaspr, plain package:web)
  takes files, folders, images, links or text pasted, dropped or picked,
  with festenao_data_transfer_web: DataTransferClipboardWeb (the paste
  events of the page, navigator.clipboard; written: a text, an image as a
  PNG in a ClipboardItem, DataTransferClipboardWriterWeb,
  dataTransferWebImageToPng), DataTransferDropZoneWeb (the
  drags over an element or the document, preventDefault, folders),
  DataTransferFilePickerWeb (a file input, accept, multiple, cancel),
  DataTransferWebFile and dataTransferContentFromBrowser (a DataTransfer
  of an event), dataTransferIsTextField. The interfaces are
  festenao_data_transfer's.
---

# festenao_data_transfer_web: paste, drop and pick in a page

The browser versions of the interfaces of `festenao_data_transfer`, on
package:web only: a jaspr page, a funi app run by jaspr, any Dart web app.
Give them to the shared code, which knows the interfaces only.

```dart
import 'package:festenao_data_transfer_web/data_transfer_web.dart';
import 'package:web/web.dart' as web;

void main() {
  var clipboard = DataTransferClipboardWeb();
  var dropZone = DataTransferDropZoneWeb(web.document);
  clipboard.onPaste.listen(openContent);
  dropZone.onDrop.listen(openContent);
  dropZone.onDragging.listen(showDropHint);
  // From a tap only.
  // var files = await const DataTransferFilePickerWeb().pick(extensions: ['mp3']);
}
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
    festenao_data_transfer_web:
      git:
        url: https://github.com/tekaly/festenao
        path: packages/festenao_data_transfer_web
      version: ">=0.1.1"
  ```
* `import 'package:festenao_data_transfer_web/data_transfer_web.dart';`:
  it imports `package:web`, so only code compiled for the browser imports
  it (the runner app of a funi app, not its shared package).

### Paste: DataTransferClipboardWeb

* `DataTransferClipboardWeb({target})`: the `paste` events of `target`
  (the document by default). A paste with a file is reported and not
  pasted in the page (`preventDefault`); text or links pasted in a text
  field stay the field's (`dataTransferIsTextField`).
* `read()` asks `navigator.clipboard.read()` (images, text, links), then
  `readText()`: the browser may ask the user, refuses without a focused
  page; never throws, `DataTransferContent.empty` then. Prefer `onPaste`
  (Ctrl+V needs no permission) and keep a Paste button as an extra.

### Copy: DataTransferClipboardWriterWeb

* `const DataTransferClipboardWriterWeb()` (`DataTransferClipboardWeb`
  writes the same way): `writeText` (`navigator.clipboard.writeText`),
  `writeImage(Future<Uint8List> bytes)`: a `ClipboardItem` of
  `image/png` whose blob is a promise, so the write starts at once,
  within the user action (Safari needs it), and the image follows.
  A JPEG, GIF or WebP is drawn on a canvas and encoded as a PNG (the
  only image type the browsers write). An error of the image (not an
  image, the read failed) is thrown as is, not the browser's.
* `canWriteImage`: `navigator.clipboard` (a secure context) and
  `ClipboardItem` (Chrome, Edge, Safari, Firefox 127 or later).
* Call it from the tap, the read of the image unawaited; the page must
  be focused (a headless test page is refused).
* `dataTransferWebImageToPng(bytes)`: the canvas conversion alone.

### Drop: DataTransferDropZoneWeb

* `DataTransferDropZoneWeb(target)`: an element, or `web.document` for the
  whole page. It listens at once and accepts every drop
  (`preventDefault` of `dragover` and `drop`): a file dropped on the zone is
  not opened by the browser. `onDragging` counts the enters and leaves of
  the children: one `true` on entering, one `false` on leaving or dropping.
* A dropped folder is a `DataTransferWebFile` with `isDirectory` and its
  `entry` (`webkitGetAsEntry`, read during the event): `listFiles()` (or
  `content.expandFolders()`) reads its files and sub folders afterwards.
* The content is read during the event (the browser empties its
  `DataTransfer` afterwards): `dataTransferContentFromBrowser(dataTransfer)`
  does that for an event of your own.
* `dispose()` stops listening and closes the streams.
* Do not add a second drop handler on the same element (a funi
  `DropTarget`): both would take the drop.

### Pick: DataTransferFilePickerWeb

* `const DataTransferFilePickerWeb().pick(extensions: ['mp3'], multiple:
  true)`: a hidden `<input type="file">` with `accept` (`.mp3,audio/mpeg`:
  the types for the phones), clicked. Call it from a tap (a browser opens
  it from a user action only). Empty on a cancel (the `cancel` event; an
  older browser never answers a cancel).

### Tests

* `dart test -p chrome` (the package has `platforms: [chrome]`). Build a
  `web.DataTransfer`, add `web.File`s to its `items`, and dispatch a
  `web.ClipboardEvent('paste', ...)` or a `web.DragEvent('drop', ...)`;
  for the picker, set the `files` of its input and dispatch `change`. A
  dropped folder cannot be built in a test, nor a clipboard written (the
  page is not focused): test the PNG conversion and the errors.
* The shared code is tested with the memory versions of
  `festenao_data_transfer`.
