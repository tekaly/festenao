import 'dart:async';

import 'data_transfer_content.dart';

/// A zone of the platform where files and links are dropped (a page, an
/// element of a page): the drags over it and what is dropped.
///
/// The web version (festenao_data_transfer_web) listens to the drag events
/// of an element; Flutter has a widget instead (`DataTransferDropTarget`).
/// [DataTransferDropZoneMemory] is the one of the tests.
abstract class DataTransferDropZone {
  /// What is dropped (never empty): files (folders flagged), links, text;
  /// a broadcast stream.
  Stream<DataTransferContent> get onDrop;

  /// True when a drag enters the zone (show where to drop), false when it
  /// leaves the zone or is dropped (before [onDrop]); a broadcast stream.
  Stream<bool> get onDragging;

  /// Stops listening to the platform; the streams are closed.
  void dispose();
}

/// A drop zone in memory: [drag] and [drop] act as the user.
class DataTransferDropZoneMemory implements DataTransferDropZone {
  // Synchronous: the end of a drag is seen before its drop.
  final _drops = StreamController<DataTransferContent>.broadcast(sync: true);
  final _dragging = StreamController<bool>.broadcast(sync: true);
  var _isDragging = false;

  @override
  Stream<DataTransferContent> get onDrop => _drops.stream;

  @override
  Stream<bool> get onDragging => _dragging.stream;

  /// A drag enters the zone ([dragging] true) or leaves it.
  void drag(bool dragging) {
    if (dragging != _isDragging) {
      _isDragging = dragging;
      _dragging.add(dragging);
    }
  }

  /// The user drops [content] (the drag ends first).
  void drop(DataTransferContent content) {
    drag(false);
    if (!content.isEmpty) {
      _drops.add(content);
    }
  }

  @override
  void dispose() {
    _drops.close();
    _dragging.close();
  }
}
