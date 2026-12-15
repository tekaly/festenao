import 'package:desktop_drop/desktop_drop.dart';
import 'package:festenao_data_transfer/data_transfer.dart';
import 'package:flutter/widgets.dart';

import 'data_transfer_xfile.dart';

/// Receives what is dropped on [child] from the system (files, folders, a
/// link or a text dragged from a browser): desktop_drop's `DropTarget`
/// (Linux, macOS, Windows, the web) answering a [DataTransferContent].
///
/// The area is the one of [child] (a drop outside it is not seen): wrap
/// the whole window to receive any drop.
class DataTransferDropTarget extends StatelessWidget {
  /// Creates a drop target around [child].
  const DataTransferDropTarget({
    super.key,
    required this.child,
    required this.onDrop,
    this.onDragEntered,
    this.onDragExited,
    this.enabled = true,
  });

  /// The area receiving the drops.
  final Widget child;

  /// What was dropped (never empty: a drop of nothing is not reported).
  final void Function(DataTransferContent content) onDrop;

  /// A drag enters the area (show where to drop).
  final VoidCallback? onDragEntered;

  /// The drag leaves the area, or it was dropped (before [onDrop]).
  final VoidCallback? onDragExited;

  /// False to ignore the drops.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    var entered = onDragEntered;
    var exited = onDragExited;
    return DropTarget(
      enable: enabled,
      onDragEntered: entered == null ? null : (_) => entered(),
      onDragExited: exited == null ? null : (_) => exited(),
      // desktop_drop reports the exit of a drop itself.
      onDragDone: (details) {
        var content = dataTransferContentFromDrop(
          details.files,
          rawText: details.rawText,
        );
        if (!content.isEmpty) {
          onDrop(content);
        }
      },
      child: child,
    );
  }
}
