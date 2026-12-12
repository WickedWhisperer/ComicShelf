import 'dart:typed_data';

import 'package:comic_shelf/features/reader/data/bounded_page_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'evicts least-recently-used entries when the entry limit is reached',
    () {
      final cache = BoundedPageCache(maximumEntries: 2, maximumBytes: 100);
      final first = Uint8List.fromList([1, 2, 3]);
      final second = Uint8List.fromList([4, 5, 6]);
      final third = Uint8List.fromList([7, 8, 9]);
      cache
        ..put('first', first)
        ..put('second', second);
      expect(cache.get('first'), same(first));
      cache.put('third', third);
      expect(cache.get('second'), isNull);
      expect(cache.get('first'), same(first));
      expect(cache.get('third'), same(third));
      expect(cache.length, 2);
    },
  );

  test('never exceeds its encoded-byte budget', () {
    final cache = BoundedPageCache(maximumEntries: 5, maximumBytes: 5);
    cache.put('too-large', Uint8List(6));
    expect(cache.length, 0);
    cache.put('small', Uint8List(4));
    cache.put('other', Uint8List(3));
    expect(cache.byteCount, lessThanOrEqualTo(5));
  });
}
