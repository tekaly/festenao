# festenao_data_transfer_web

The browser versions of the interfaces of
[festenao_data_transfer](../festenao_data_transfer), on package:web only (a
jaspr page, a funi app run by jaspr, a plain web app):

* `DataTransferClipboardWeb`: the paste events of a page,
  `navigator.clipboard`, read and written;
* `DataTransferClipboardWriterWeb`: a text, or an image as a PNG, in
  `navigator.clipboard`;
* `DataTransferDropZoneWeb`: the drags over an element or the whole page,
  dropped folders listed;
* `DataTransferFilePickerWeb`: a file input;
* `DataTransferWebFile`, `dataTransferContentFromBrowser`: the files and
  the content of a browser's `DataTransfer`.

Tests: `dart test` (Chrome).

How to use it: [skills/festenao-data-transfer-web/SKILL.md](skills/festenao-data-transfer-web/SKILL.md).
