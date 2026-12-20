# festenao_data_transfer

What a drop, a paste or a file picker gives (files, folders, images, links,
text) as one pure Dart model, and the clipboard (read, and written: a
text, an image), a drop zone and a file picker as interfaces, with their
memory versions for tests.

The platform versions implement them:

* [festenao_data_transfer_flutter](../../packages_flutter/festenao_data_transfer_flutter):
  a drop target widget (desktop_drop), the clipboard of the system
  (pasteboard), a file picker (file_selector);
* [festenao_data_transfer_web](../festenao_data_transfer_web): the paste
  events and `navigator.clipboard` of a page, a drop zone on an element, a
  file input (package:web: a jaspr, funi or plain web page).

Shared code (a funi app, a controller) depends on this package only, the
runner app gives the implementation.

How to use it: [skills/festenao-data-transfer/SKILL.md](skills/festenao-data-transfer/SKILL.md).
