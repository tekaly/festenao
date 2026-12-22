import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:web/web.dart' as web;

import 'clipboard_writer_web.dart';

/// A [DataTransferFile] over a browser's `File` (dropped, pasted, picked).
class DataTransferWebFile extends DataTransferFile {
  /// Wraps [file]; [isDirectory] for a folder dropped (it has no bytes),
  /// whose [entry] lists its files.
  DataTransferWebFile(this.file, {this.isDirectory = false, this.entry});

  /// The file of the browser.
  final web.File file;

  /// The entry of a dropped item (`webkitGetAsEntry`), null otherwise: the
  /// files of a folder are read through it.
  final web.FileSystemEntry? entry;

  @override
  final bool isDirectory;

  /// The files of the folder dropped, read through its [entry] (sorted by
  /// their path in it); empty for a file or a folder the browser does not
  /// read.
  @override
  Future<List<DataTransferFile>> listFiles() async {
    var entry = this.entry;
    if (!isDirectory || entry == null || !entry.isDirectory) {
      return const [];
    }
    var found = <(String, DataTransferFile)>[];
    Future<void> walk(web.FileSystemDirectoryEntry directory) async {
      for (var child in await _readEntries(directory)) {
        if (child.isDirectory) {
          await walk(child as web.FileSystemDirectoryEntry);
        } else if (child.isFile) {
          var file = await _entryFile(child as web.FileSystemFileEntry);
          found.add((child.fullPath, DataTransferWebFile(file)));
        }
      }
    }

    try {
      await walk(entry as web.FileSystemDirectoryEntry);
    } catch (_) {
      // A folder the browser does not read (removed, no access): what was
      // read.
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (var (_, file) in found) file];
  }

  @override
  String get name => file.name;

  @override
  String? get mimeType =>
      file.type.isEmpty ? dataTransferMimeTypeFromName(name) : file.type;

  @override
  Future<int> length() async => file.size;

  @override
  Future<Uint8List> readAsBytes() async {
    if (isDirectory) {
      throw StateError('$name is a folder');
    }
    return _blobBytes(file);
  }
}

Future<Uint8List> _blobBytes(web.Blob blob) async =>
    (await blob.arrayBuffer().toDart).toDart.asUint8List();

/// The entries of [directory], read in batches until an empty one.
Future<List<web.FileSystemEntry>> _readEntries(
  web.FileSystemDirectoryEntry directory,
) async {
  var reader = directory.createReader();
  var entries = <web.FileSystemEntry>[];
  while (true) {
    var completer = Completer<List<web.FileSystemEntry>>();
    reader.readEntries(
      (JSArray<web.FileSystemEntry> batch) {
        completer.complete(batch.toDart);
      }.toJS,
      (web.DOMException error) {
        completer.completeError(error);
      }.toJS,
    );
    var batch = await completer.future;
    if (batch.isEmpty) {
      return entries;
    }
    entries.addAll(batch);
  }
}

/// The file of [entry].
Future<web.File> _entryFile(web.FileSystemFileEntry entry) {
  var completer = Completer<web.File>();
  entry.file(
    (web.File file) {
      completer.complete(file);
    }.toJS,
    (web.DOMException error) {
      completer.completeError(error);
    }.toJS,
  );
  return completer.future;
}

/// The content of a browser's `DataTransfer` (of a drop or a paste): its
/// files (a folder dropped flagged, see [DataTransferFile.isDirectory]), its
/// `text/plain`, the links of its `text/uri-list`.
///
/// Read it during the event: the browser empties it afterwards.
DataTransferContent dataTransferContentFromBrowser(web.DataTransfer? data) {
  if (data == null) {
    return DataTransferContent.empty;
  }
  var files = <DataTransferFile>[];
  var items = data.items;
  for (var i = 0; i < items.length; i++) {
    var item = items[i];
    if (item.kind != 'file') {
      continue;
    }
    var file = item.getAsFile();
    if (file == null) {
      continue;
    }
    // Read now: the item is emptied after the event, its entry stays.
    var entry = item.webkitGetAsEntry();
    files.add(
      DataTransferWebFile(
        file,
        isDirectory: entry?.isDirectory ?? false,
        entry: entry,
      ),
    );
  }
  if (files.isEmpty) {
    var list = data.files;
    for (var i = 0; i < list.length; i++) {
      var file = list.item(i);
      if (file != null) {
        files.add(DataTransferWebFile(file));
      }
    }
  }
  var text = data.getData('text/plain');
  return DataTransferContent(
    files: files,
    text: text.isEmpty ? null : text,
    uris: dataTransferParseUriList(data.getData('text/uri-list')).uris,
  );
}

/// Whether [target] is a text field: an input, a text area or an editable
/// element (a paste there is the field's).
bool dataTransferIsTextField(web.EventTarget? target) {
  if (target == null || !target.isA<web.Element>()) {
    return false;
  }
  var element = target as web.Element;
  if (element.isA<web.HTMLTextAreaElement>()) {
    return true;
  }
  if (element.isA<web.HTMLInputElement>()) {
    var type = (element as web.HTMLInputElement).type;
    return !const {
      'button',
      'checkbox',
      'color',
      'file',
      'hidden',
      'image',
      'radio',
      'range',
      'reset',
      'submit',
    }.contains(type);
  }
  return element.isA<web.HTMLElement>() &&
      (element as web.HTMLElement).isContentEditable;
}

/// The clipboard of a page: [onPaste] follows the `paste` events of
/// [target] (the document by default: Ctrl+V, Cmd+V, the Paste of a menu),
/// [read] asks `navigator.clipboard` (the browser may ask the user first);
/// written as [DataTransferClipboardWriterWeb] does.
///
/// A paste in a text field with no file, or with a text and its picture (the
/// cells of a spreadsheet), stays the field's (not reported); a paste
/// reported is not pasted in the page (`preventDefault`).
class DataTransferClipboardWeb
    implements DataTransferClipboard, DataTransferClipboardWriter {
  /// Creates the clipboard of the paste events of [target] (the document
  /// when null).
  DataTransferClipboardWeb({web.EventTarget? target})
    : _target = target ?? web.document;

  final web.EventTarget _target;
  StreamSubscription<web.ClipboardEvent>? _subscription;

  late final _pastes = StreamController<DataTransferContent>.broadcast(
    onListen: () {
      _subscription = web.EventStreamProviders.pasteEvent
          .forTarget(_target)
          .listen(_onPaste);
    },
    onCancel: () {
      _subscription?.cancel();
      _subscription = null;
    },
  );

  void _onPaste(web.ClipboardEvent event) {
    var content = dataTransferContentFromBrowser(event.clipboardData);
    if (content.isEmpty) {
      return;
    }
    if (dataTransferIsTextField(event.target)) {
      var onlyImages = content.images.length == content.files.length;
      if (content.files.isEmpty || (content.text != null && onlyImages)) {
        return;
      }
    }
    event.preventDefault();
    _pastes.add(content);
  }

  @override
  Stream<DataTransferContent> get onPaste => _pastes.stream;

  @override
  Future<DataTransferContent> read() async {
    var clipboard = web.window.navigator.clipboard;
    try {
      var files = <DataTransferFile>[];
      String? text;
      var uris = <Uri>[];
      for (var item in (await clipboard.read().toDart).toDart) {
        for (var type in item.types.toDart.map((type) => type.toDart)) {
          if (type.startsWith('image/')) {
            var bytes = await _blobBytes(await item.getType(type).toDart);
            var extension = dataTransferExtensionFromMimeType(type) ?? 'png';
            files.add(
              DataTransferFile.fromBytes(
                bytes,
                name: 'image.$extension',
                mimeType: type,
              ),
            );
          } else if (type == 'text/plain') {
            var blob = await item.getType(type).toDart;
            text = (await blob.text().toDart).toDart;
          } else if (type == 'text/uri-list') {
            var blob = await item.getType(type).toDart;
            uris.addAll(
              dataTransferParseUriList((await blob.text().toDart).toDart).uris,
            );
          }
        }
      }
      return DataTransferContent(
        files: files,
        text: text == null || text.isEmpty ? null : text,
        uris: uris,
      );
    } catch (_) {
      // Refused (no permission, the page not focused) or not supported
      // (navigator.clipboard.read): the text only, if allowed.
    }
    try {
      var text = (await clipboard.readText().toDart).toDart;
      return text.isEmpty
          ? DataTransferContent.empty
          : DataTransferContent(text: text);
    } catch (_) {
      return DataTransferContent.empty;
    }
  }

  static const _writer = DataTransferClipboardWriterWeb();

  @override
  Future<void> writeText(String text) => _writer.writeText(text);

  @override
  bool get canWriteImage => _writer.canWriteImage;

  @override
  Future<void> writeImage(Future<Uint8List> bytes) => _writer.writeImage(bytes);

  @override
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _pastes.close();
  }
}

/// A drop zone on [target] (an element, or the document for the whole
/// page): the drags entering and leaving it, what is dropped on it.
///
/// It accepts every drop (`preventDefault` of `dragover` and `drop`): the
/// browser does not open a file dropped on it. [dispose] stops it.
class DataTransferDropZoneWeb implements DataTransferDropZone {
  /// Listens to the drags over [target] at once (a drop before a listener
  /// is not opened by the browser either).
  DataTransferDropZoneWeb(web.EventTarget target) {
    _subscriptions.addAll([
      web.EventStreamProviders.dragEnterEvent.forTarget(target).listen((event) {
        event.preventDefault();
        if (_depth++ == 0) {
          _dragging.add(true);
        }
      }),
      web.EventStreamProviders.dragOverEvent.forTarget(target).listen((event) {
        event.preventDefault();
        (event as web.DragEvent).dataTransfer?.dropEffect = 'copy';
      }),
      web.EventStreamProviders.dragLeaveEvent.forTarget(target).listen((_) {
        if (_depth > 0 && --_depth == 0) {
          _dragging.add(false);
        }
      }),
      web.EventStreamProviders.dropEvent.forTarget(target).listen((event) {
        event.preventDefault();
        var content = dataTransferContentFromBrowser(
          (event as web.DragEvent).dataTransfer,
        );
        if (_depth > 0) {
          _depth = 0;
          _dragging.add(false);
        }
        if (!content.isEmpty) {
          _drops.add(content);
        }
      }),
    ]);
  }

  // Synchronous: in the order of the events, the content read during the
  // drop.
  final _drops = StreamController<DataTransferContent>.broadcast(sync: true);
  final _dragging = StreamController<bool>.broadcast(sync: true);

  final _subscriptions = <StreamSubscription<web.Event>>[];

  /// The drag enter events not left yet: a drag over a child of the zone
  /// enters it before it leaves the zone.
  var _depth = 0;

  @override
  Stream<DataTransferContent> get onDrop => _drops.stream;

  @override
  Stream<bool> get onDragging => _dragging.stream;

  @override
  void dispose() {
    for (var subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _drops.close();
    _dragging.close();
  }
}

/// The file picker of a browser: a file input, clicked.
///
/// A browser opens it from a user action only (a tap): [pick] answers
/// nothing until the user chooses or cancels (an old browser without the
/// `cancel` event never answers a cancel).
class DataTransferFilePickerWeb implements DataTransferFilePicker {
  /// Creates the file picker of the page.
  const DataTransferFilePickerWeb();

  @override
  Future<List<DataTransferFile>> pick({
    List<String> extensions = const [],
    bool multiple = true,
  }) {
    var input = web.HTMLInputElement()
      ..type = 'file'
      ..multiple = multiple;
    input.style.display = 'none';
    if (extensions.isNotEmpty) {
      // The types too: a phone filters on them.
      input.accept = {
        for (var extension in extensions) ...[
          '.$extension',
          ?dataTransferMimeTypeFromName('file.$extension'),
        ],
      }.join(',');
    }
    var completer = Completer<List<DataTransferFile>>();
    var subscriptions = <StreamSubscription<web.Event>>[];
    void done(List<DataTransferFile> files) {
      for (var subscription in subscriptions) {
        subscription.cancel();
      }
      input.remove();
      if (!completer.isCompleted) {
        completer.complete(files);
      }
    }

    subscriptions.addAll([
      web.EventStreamProviders.changeEvent.forTarget(input).listen((_) {
        var list = input.files;
        done([
          if (list != null)
            for (var i = 0; i < list.length; i++)
              ?switch (list.item(i)) {
                var file? => DataTransferWebFile(file),
                null => null,
              },
        ]);
      }),
      web.EventStreamProviders.cancelEvent
          .forTarget(input)
          .listen((_) => done(const [])),
    ]);
    // In the page: some browsers do not open a detached input.
    web.document.body?.append(input);
    input.click();
    return completer.future;
  }
}
