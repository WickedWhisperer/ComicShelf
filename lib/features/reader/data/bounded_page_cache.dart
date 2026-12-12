import 'dart:collection';
import 'dart:typed_data';

class BoundedPageCache {
  BoundedPageCache({
    this.maximumEntries = 3,
    this.maximumBytes = 24 * 1024 * 1024,
  }) : assert(maximumEntries > 0),
       assert(maximumBytes > 0);

  final int maximumEntries;
  final int maximumBytes;
  final LinkedHashMap<String, Uint8List> _entries = LinkedHashMap();
  int _byteCount = 0;
  int get byteCount => _byteCount;
  int get length => _entries.length;

  Uint8List? get(String key) {
    final value = _entries.remove(key);
    if (value != null) _entries[key] = value;
    return value;
  }

  void put(String key, Uint8List value) {
    if (value.lengthInBytes > maximumBytes) return;
    final previous = _entries.remove(key);
    if (previous != null) _byteCount -= previous.lengthInBytes;
    while (_entries.isNotEmpty &&
        (_entries.length >= maximumEntries ||
            _byteCount + value.lengthInBytes > maximumBytes)) {
      final oldest = _entries.remove(_entries.keys.first)!;
      _byteCount -= oldest.lengthInBytes;
    }
    _entries[key] = value;
    _byteCount += value.lengthInBytes;
  }

  void clear() {
    _entries.clear();
    _byteCount = 0;
  }
}
