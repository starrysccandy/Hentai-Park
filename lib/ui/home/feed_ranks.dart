/// Ranks belong to a single snapshot. Appended pages and retries extend it.
class FeedRanks {
  final _counts = <String, int>{};
  final _positions = <String, (int, int)>{};

  void clear() {
    _counts.clear();
    _positions.clear();
  }

  void startPage({required bool refresh, required int page}) {
    if (refresh && page == 1) clear();
  }

  void add(String uid, String source, int siteOrder) {
    _positions.putIfAbsent(
      uid,
      () => (
        _counts.update(source, (rank) => rank + 1, ifAbsent: () => 1),
        siteOrder,
      ),
    );
  }

  int siteOrder(String uid) => _positions[uid]?.$2 ?? 0;

  int compare(String a, String b) {
    final first = _positions[a];
    final second = _positions[b];
    if (first == null || second == null) return 0;
    final position = first.$1.compareTo(second.$1);
    return position != 0 ? position : first.$2.compareTo(second.$2);
  }
}
