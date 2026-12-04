import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The title of an app bar that turns into a text field on tap: a path to
/// copy, or one to type or paste and go to.
///
/// The field opens with its whole text selected (a copy is a `Ctrl+C` away,
/// a paste replaces it), a copy button at its end. `Enter` submits it to
/// [onSubmitted], which says whether it is done: false keeps the field open,
/// to fix what was typed. `Escape`, or a tap elsewhere, closes it unchanged.
class ExplorerEditableTitle extends StatefulWidget {
  /// What the title says, and what the field starts with.
  final String text;

  /// What the field was submitted with: true closes it, false keeps it open.
  final Future<bool> Function(String text) onSubmitted;

  /// Title saying [text], [onSubmitted] taking what is typed in its place.
  const ExplorerEditableTitle({
    super.key,
    required this.text,
    required this.onSubmitted,
  });

  @override
  State<ExplorerEditableTitle> createState() => _ExplorerEditableTitleState();
}

class _ExplorerEditableTitleState extends State<ExplorerEditableTitle> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  var _isEditing = false;

  /// True while [ExplorerEditableTitle.onSubmitted] runs: the field stays
  /// open even if a dialog it shows takes the focus.
  var _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus && _isEditing && !_isSubmitting) {
      setState(() {
        _isEditing = false;
      });
    }
  }

  void _edit() {
    _controller.value = TextEditingValue(
      text: widget.text,
      selection: TextSelection(baseOffset: 0, extentOffset: widget.text.length),
    );
    setState(() {
      _isEditing = true;
    });
    _focusNode.requestFocus();
  }

  void _cancel() {
    setState(() {
      _isEditing = false;
    });
  }

  Future<void> _submit(String text) async {
    if (_isSubmitting) {
      return;
    }
    _isSubmitting = true;
    bool done;
    try {
      done = await widget.onSubmitted(text.trim());
    } finally {
      _isSubmitting = false;
    }
    if (!mounted) {
      return;
    }
    if (done) {
      _cancel();
    } else {
      _focusNode.requestFocus();
    }
  }

  Future<void> _copy() async {
    var messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: _controller.text));
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Copied')));
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isEditing) {
      return Tooltip(
        message: 'Tap to edit or copy',
        waitDuration: const Duration(milliseconds: 600),
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _edit,
            child: Text(
              widget.text,
              overflow: TextOverflow.fade,
              softWrap: false,
            ),
          ),
        ),
      );
    }
    var theme = Theme.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        autocorrect: false,
        enableSuggestions: false,
        style:
            theme.appBarTheme.titleTextStyle ??
            theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          suffixIcon: IconButton(
            icon: const Icon(Icons.copy, size: 18),
            tooltip: 'Copy',
            onPressed: _copy,
          ),
        ),
        // Enter must not close the field: a path not found keeps it open.
        onEditingComplete: () {},
        onSubmitted: _submit,
      ),
    );
  }
}
