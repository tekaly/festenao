import 'package:festenao_form_flutter/src/form_cursor_pager.dart';
import 'package:flutter_test/flutter_test.dart';

/// [count] numbers, the last first, listed by a cursor (the last number of
/// the previous page) as `form/entry_list` lists its answers; [cursors] the
/// cursor of each read.
FormCursorPageGetter<int> _numbers(int count, List<String?> cursors) =>
    (cursor, limit) async {
      cursors.add(cursor);
      var from = cursor == null ? count : int.parse(cursor) - 1;
      var items = [for (var i = from; i >= 1 && i > from - limit; i--) i];
      return (items: items, next: items.isEmpty ? null : '${items.last}');
    };

void main() {
  test('read in order, as far as asked, kept', () async {
    var cursors = <String?>[];
    var pager = FormCursorPager<int>(
      getPage: _numbers(25, cursors),
      apiPageSize: 10,
    );
    expect(await pager.getItems(0, 5), [25, 24, 23, 22, 21]);
    expect(cursors, [null]);
    // Within what was read: no call.
    expect(await pager.getItems(5, 5), [20, 19, 18, 17, 16]);
    expect(cursors, [null]);
    // Past it: the next pages, in order.
    expect(await pager.getItems(18, 5), [7, 6, 5, 4, 3]);
    expect(cursors, [null, '16', '6']);
    expect(pager.isDone, isTrue);
    // The end: fewer, then none.
    expect(await pager.getItems(23, 5), [2, 1]);
    expect(await pager.getItems(30, 5), isEmpty);
    expect(cursors, hasLength(3));
  });

  test('a full last page: one more read finds the end', () async {
    var cursors = <String?>[];
    var pager = FormCursorPager<int>(
      getPage: _numbers(20, cursors),
      apiPageSize: 10,
    );
    expect(await pager.getItems(15, 10), [5, 4, 3, 2, 1]);
    expect(cursors, [null, '11', '1']);
    expect(pager.isDone, isTrue);
  });

  test('kept items only, the list not ended early', () async {
    var pager = FormCursorPager<int>(
      getPage: _numbers(30, []),
      apiPageSize: 10,
      keep: (i) => i.isEven,
    );
    expect(await pager.getItems(0, 8), [30, 28, 26, 24, 22, 20, 18, 16]);
    expect(await pager.getItems(8, 10), [14, 12, 10, 8, 6, 4, 2]);
  });

  test('pages asked at once, read once', () async {
    var cursors = <String?>[];
    var pager = FormCursorPager<int>(
      getPage: _numbers(40, cursors),
      apiPageSize: 10,
    );
    var results = await Future.wait([
      pager.getItems(0, 10),
      pager.getItems(10, 10),
      pager.getItems(20, 10),
    ]);
    expect(results.map((page) => page.first), [40, 30, 20]);
    expect(cursors, [null, '31', '21']);
  });
}
