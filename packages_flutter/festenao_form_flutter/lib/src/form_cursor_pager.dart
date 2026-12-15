import 'dart:math';

/// One page of an api listing the last first: its items and the cursor of
/// the next page (the `created` of its last item), null at the end.
typedef FormCursorPage<T> = ({List<T> items, String? next});

/// Reads the page after [cursor] (null: the first page) of [limit] items.
typedef FormCursorPageGetter<T> = Future<FormCursorPage<T>> Function(
  String? cursor,
  int limit,
);

/// The items of an api paged by a cursor (`limit` and `before`, as
/// `form/entry_list`, `form/report_list`) served by offset and limit, as a
/// lazy list (`LazyListController`) reads them: the pages are read in
/// order, as far as asked, and kept; [keep] leaves items out (the test
/// answers hidden) without ending the list early.
class FormCursorPager<T> {
  /// Reads a page.
  final FormCursorPageGetter<T> getPage;

  /// The items read from the api at once.
  final int apiPageSize;

  /// The items listed, all of them when null.
  final bool Function(T item)? keep;

  final _items = <T>[];
  String? _cursor;
  var _done = false;
  Future<void>? _reading;

  /// The pager of [getPage].
  FormCursorPager({required this.getPage, this.apiPageSize = 100, this.keep});

  /// Whether every item was read.
  bool get isDone => _done;

  /// The items read so far (those kept).
  List<T> get items => List.unmodifiable(_items);

  /// The items from [offset], [limit] at most, fewer at the end: what a
  /// lazy list asks.
  Future<List<T>> getItems(int offset, int limit) async {
    while (_items.length < offset + limit && !_done) {
      await (_reading ??= _readNext().whenComplete(() {
        _reading = null;
      }));
    }
    if (offset >= _items.length) {
      return <T>[];
    }
    return _items.sublist(offset, min(offset + limit, _items.length));
  }

  Future<void> _readNext() async {
    var page = await getPage(_cursor, apiPageSize);
    var keep = this.keep;
    _items.addAll(keep == null ? page.items : page.items.where(keep));
    _cursor = page.next;
    if (page.next == null || page.items.length < apiPageSize) {
      _done = true;
    }
  }
}
