// The shared "load as you scroll" list: pages append, a filter change starts
// over, and a slow answer to the old filter is thrown away.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/explore/kit.dart';

void main() {
  test('pages append until the last one', () async {
    final p = Paged<int>((page) async => PageResult([page * 10], 3));
    await p.more();
    await p.more();
    await p.more();
    await p.more(); // nothing after the last page
    expect(p.items, [10, 20, 30]);
    expect(p.hasMore, isFalse);
  });

  test('reset starts over; the old slow answer is ignored', () async {
    final slow = Completer<PageResult<String>>();
    var calls = 0;
    final p = Paged<String>((page) {
      calls++;
      return calls == 1
          ? slow.future
          : Future.value(const PageResult(['new'], 1));
    });
    final first = p.more();
    await p.reset();
    slow.complete(const PageResult(['old'], 1));
    await first;
    expect(p.items, ['new']);
  });
}
