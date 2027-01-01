import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/localization.dart';
import '../../core/models.dart';
import '../../core/settings.dart';
import '../../core/tag_blocklist.dart';
import '../../engine/source_manager.dart';
import '../../images/image_tasks.dart';
import '../../images/park_image.dart';
import '../kit/kit.dart';
import '../settings/blocklist_page.dart';
import '../widgets/common.dart' show SourceErrorX;
import '../widgets/on_visible.dart';
import '../widgets/paged_grid.dart';
import 'feed_ranks.dart';

typedef _SiteFeed = ({String source, String feed, String revision});
typedef _FeedPosition = (int, int, String?);

_SiteFeed? _videoFeed(InstalledSource source, {bool popular = false}) {
  final manifest = source.manifest!;
  if (manifest.kind != MediaKind.video ||
      manifest.category == SourceCategory.live ||
      manifest.metadataOnly ||
      manifest.rankingOnly ||
      manifest.reverseSearchOnly) {
    return null;
  }
  final keys = popular
      ? switch (source.key) {
          'yas' => const ['best'],
          _ => const ['popular', 'hot', 'trending'],
        }
      : switch (source.key) {
          'ydc' => const ['update'],
          'yas' => const ['index'],
          _ => const ['latest', 'recent', 'newest', 'update', 'new'],
        };
  for (final key in keys) {
    if (manifest.feeds.any((feed) => feed.key == key)) {
      return (source: source.key, feed: key, revision: source.sha256);
    }
  }
  return null;
}

int? _publishedMillis(WorkItem item) {
  var raw = item.json['date'];
  if (raw == null || raw.toString().trim().isEmpty) raw = item.uploaded;
  if (raw is num) return item.workDate?.millisecondsSinceEpoch;
  var text = raw.toString().trim();
  // YDC's list payload embeds publishedAt as the final part of its subtitle.
  if (text.isEmpty && item.source == 'ydc') {
    text = item.subtitle.split(' · ').last.trim();
  }
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}(?:[ T]|$)').hasMatch(text)) return null;
  final date = DateTime.tryParse(text);
  if (date == null) return null;
  return (date.isUtc
          ? date
          : DateTime.utc(
              date.year,
              date.month,
              date.day,
              date.hour,
              date.minute,
              date.second,
              date.millisecond,
              date.microsecond,
            ))
      .millisecondsSinceEpoch;
}

int _newestFirst(WorkItem a, WorkItem b) {
  final first = _publishedMillis(a);
  final second = _publishedMillis(b);
  if (first == null) return second == null ? 0 : 1;
  return second == null ? -1 : second.compareTo(first);
}

class LatestVideosSliver extends StatefulWidget {
  LatestVideosSliver({
    super.key,
    required this.sourceManager,
    required Iterable<InstalledSource> sources,
    required this.showBlocked,
    this.favorites = const {},
    this.watchCompleted,
    this.readHistory,
    this.historyChanges,
    this.preloadCover,
  }) : _latest = sources.map(_videoFeed).nonNulls.toList(growable: false),
       _popular = sources
           .map((source) => _videoFeed(source, popular: true))
           .nonNulls
           .toList(growable: false);

  final SourceManager sourceManager;
  final List<_SiteFeed> _latest;
  final List<_SiteFeed> _popular;
  final bool showBlocked;
  final Set<String> favorites;
  final Iterable<WorkItem> Function()? readHistory;
  final Listenable? historyChanges;
  final Stream<Set<String>> Function()? watchCompleted;
  final Future<void> Function(WorkItem, CancelToken)? preloadCover;

  @override
  State<LatestVideosSliver> createState() => LatestVideosSliverState();
}

enum _ExploreOrder { latest, popular, visited, recommended }

class LatestVideosSliverState extends State<LatestVideosSliver>
    with WidgetsBindingObserver {
  static const _filterStorageKey = 'explore-video-filters';
  SourceManager get _sources => widget.sourceManager;
  CancelToken _cancel = CancelToken();
  late PagedController _controller = _createController();
  bool _started = false;
  bool _restored = false;
  _ExploreOrder _order = _ExploreOrder.latest;
  final _visits = <String, int>{};
  final _historyTags = <String, int>{};
  Set<String> _preferred = const {};
  late final _personalization = Listenable.merge([
    AppSettings.instance.watch(const {'explorePreferredTags'}),
    TagBlocklist.changes,
  ]);
  bool get _personalized =>
      widget.readHistory != null &&
      (_order == _ExploreOrder.visited || _order == _ExploreOrder.recommended);
  bool get _recommend => _personalized && _order == _ExploreOrder.recommended;
  bool get _popular => _order == _ExploreOrder.popular;
  bool _favoritesOnly = false;
  bool _hideCompleted = false;
  Set<String> _completed = const {};
  StreamSubscription<Set<String>>? _completion;
  final _failures = <String, ({_FeedPosition position, SourceError error})>{};
  final _ranks = FeedRanks();
  _FeedPosition? _retry;
  final _visibleCards = <String>{};
  Timer? _preloadTimer;
  CancelToken? _preloadCancel;
  List<(String, String)> _preloaded = const [];

  bool get _usingPopular => _popular && widget._popular.isNotEmpty;

  List<_SiteFeed> _feeds(LatestVideosSliver view) {
    final feeds = _popular && view._popular.isNotEmpty
        ? view._popular
        : view._latest;
    return _favoritesOnly
        ? feeds.where((feed) => view.favorites.contains(feed.source)).toList()
        : feeds;
  }

  PageLoader _loader({bool refresh = false}) {
    final feeds = _feeds(widget);
    final cancel = _cancel;
    return (page, cursor) =>
        _loadPage(feeds, page, cursor, cancel, refresh: refresh);
  }

  PagedController _createController() {
    final popular = _usingPopular;
    return PagedController(
        _loader(),
        source: '',
        compareItems: (a, b) {
          if (_personalized) {
            if (_recommend) {
              final score = _score(b).compareTo(_score(a));
              if (score != 0) return score;
            } else {
              final visits = (_visits[b.source] ?? 0).compareTo(
                _visits[a.source] ?? 0,
              );
              if (visits != 0) return visits;
              if (_visits.isNotEmpty) {
                final siteOrder = _ranks
                    .siteOrder(a.uid)
                    .compareTo(_ranks.siteOrder(b.uid));
                if (siteOrder != 0) return siteOrder;
              }
            }
          }
          final dateOrder = popular ? 0 : _newestFirst(a, b);
          if (dateOrder != 0) return dateOrder;
          return _ranks.compare(a.uid, b.uid);
        },
      )
      ..showBlocked = widget.showBlocked
      ..setItemFilter(_showCard)
      ..addListener(_scheduleCoverPreload);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored) return;
    _restored = true;
    final saved = PageStorage.maybeOf(context)
        ?.readState(context, identifier: _filterStorageKey);
    if (saved case (
      final Object order,
      final bool favorites,
      final bool completed,
    )) {
      _order = switch (order) {
        true || 'popular' =>
          widget._popular.isEmpty
              ? _ExploreOrder.latest
              : _ExploreOrder.popular,
        'visited' when widget.readHistory != null => _ExploreOrder.visited,
        'recommended' when widget.readHistory != null =>
          _ExploreOrder.recommended,
        _ => _ExploreOrder.latest,
      };
      _favoritesOnly = favorites;
      _hideCompleted = completed && widget.watchCompleted != null;
      // The controller is initialized lazily with the restored filters.
      _computeRanking();
      _listenForCompletion(apply: false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _personalization.addListener(_filtersChanged);
    widget.historyChanges?.addListener(_updateRanking);
  }

  static Set<String> _tags(Iterable<String> tags) => tags
      .map((tag) => tag.trim().toLowerCase())
      .where((tag) => tag.isNotEmpty)
      .toSet();

  int _score(WorkItem item) {
    var score = 0;
    for (final tag in _tags(item.tags)) {
      score += (_historyTags[tag] ?? 0).clamp(0, 3);
      if (_preferred.contains(tag)) score += 4;
    }
    return score;
  }

  void _computeRanking() {
    _visits.clear();
    _historyTags.clear();
    _preferred = const {};
    if (!_personalized) return;
    final rules = TagBlocklist.current();
    final eligible = _feeds(widget).map((feed) => feed.source).toSet();
    final seen = <String>{};
    for (final item in widget.readHistory!()) {
      if (!eligible.contains(item.source) ||
          rules.matchItem(item) != null ||
          !seen.add(item.uid)) {
        continue;
      }
      _visits.update(item.source, (count) => count + 1, ifAbsent: () => 1);
      if (_recommend) {
        for (final tag in _tags(item.tags)) {
          _historyTags.update(tag, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
    if (_recommend) {
      _preferred = _tags(AppSettings.instance.explorePreferredTags);
    }
  }

  void _filtersChanged() {
    _updateRanking();
    if (_recommend) _revealFeedStart();
  }

  void _updateRanking() {
    if (!mounted || !_personalized) return;
    _computeRanking();
    _controller.setItemFilter(_showCard);
  }

  void _selectOrder(_ExploreOrder order) {
    if (_order == order) return;
    final reload = _popular || order == _ExploreOrder.popular;
    setState(() {
      _order = order;
      _computeRanking();
      if (reload) {
        _restart();
      } else {
        _controller.setItemFilter(_showCard);
      }
    });
    _saveFilters();
  }

  Future<void> _editTags() async {
    final settings = AppSettings.instance;
    var input = settings.explorePreferredTags.join('\n');
    final tags = await showDialog<Set<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('偏好标签')),
        content: TextFormField(
          initialValue: input,
          decoration: InputDecoration(labelText: tr('每行一个标签')),
          maxLines: 5,
          maxLength: 1024,
          onChanged: (value) => input = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(
              context,
              _tags(input.split('\n')).take(32).toSet(),
            ),
            child: Text(tr('保存')),
          ),
        ],
      ),
    );
    if (mounted && tags != null && widget.readHistory != null) {
      settings.explorePreferredTags = tags;
    }
  }

  void _listenForCompletion({bool apply = true}) {
    unawaited(_completion?.cancel());
    _completion = null;
    if (!_hideCompleted) _completed = const {};
    if (apply) _applyCompletionFilter();
    if (!_hideCompleted) return;
    _completion = widget.watchCompleted?.call().listen(
      (completed) {
        if (!mounted || !_hideCompleted) return;
        _completed = completed;
        _applyCompletionFilter();
      },
      onError: (Object _) {
        if (!mounted || !_hideCompleted) return;
        _completed = const {};
        _applyCompletionFilter();
      },
    );
  }

  bool _showCard(WorkItem item) =>
      _failures[item.source]?.error.status != 451 &&
      (!_recommend || TagBlocklist.current().matchItem(item) == null) &&
      (!_hideCompleted || !_completed.contains(item.uid));

  void _applyCompletionFilter() => _controller.setItemFilter(_showCard);

  void _restart() {
    _cancel.cancel();
    _cancel = CancelToken();
    _resetPreload();
    _controller.dispose();
    _failures.clear();
    _ranks.clear();
    _retry = null;
    _controller = _createController();
    _started = false;
  }

  // This feed follows other shelves. Reset only if the old offset is
  // already inside it, so switching a chip never jumps past the controls.
  void _revealFeedStart() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final render = context.findRenderObject();
      if (render == null || !render.attached) return;
      Scrollable.maybeOf(context)?.position.ensureVisible(
        render,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void _saveFilters() {
    _revealFeedStart();
    PageStorage.maybeOf(context)?.writeState(context, (
      _order.name,
      _favoritesOnly,
      _hideCompleted,
    ), identifier: _filterStorageKey);
  }

  @override
  void didUpdateWidget(LatestVideosSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.historyChanges != widget.historyChanges) {
      oldWidget.historyChanges?.removeListener(_updateRanking);
      widget.historyChanges?.addListener(_updateRanking);
    }
    final lostPopular = _popular && widget._popular.isEmpty;
    if (lostPopular) _order = _ExploreOrder.latest;
    if (widget.readHistory == null &&
        oldWidget.readHistory != null &&
        (_order == _ExploreOrder.visited ||
            _order == _ExploreOrder.recommended)) {
      _order = _ExploreOrder.latest;
      _revealFeedStart();
      _computeRanking();
      _controller.setItemFilter(_showCard);
    }
    if (widget.sourceManager != oldWidget.sourceManager ||
        !listEquals(_feeds(widget), _feeds(oldWidget)) ||
        lostPopular) {
      _revealFeedStart();
      _computeRanking();
      _restart();
    } else if (widget.showBlocked != oldWidget.showBlocked) {
      _controller.setVisibility(blocked: widget.showBlocked);
    }
    if ((widget.watchCompleted == null) != (oldWidget.watchCompleted == null)) {
      if (widget.watchCompleted == null && _hideCompleted) {
        _hideCompleted = false;
        _revealFeedStart();
      }
      _listenForCompletion();
    }
  }

  Future<void> refresh() async {
    if (!_started) return;
    _cancel.cancel();
    _cancel = CancelToken();
    _resetPreload(clearVisible: false);
    _retry = null;
    _controller.loader = _loader(refresh: true);
    await _controller.refresh(retainItems: true);
  }

  Future<WorkPage> _loadPage(
    List<_SiteFeed> feeds,
    int page,
    String? cursor,
    CancelToken cancel, {
    required bool refresh,
  }) async {
    final prior = refresh && page == 1
        ? _controller.loadedItems
        : const <WorkItem>[];
    final List<_FeedPosition> pending = cursor == null && page == 1
        ? [for (var i = 0; i < feeds.length; i++) (i, 1, null)]
        : cursor == null
        ? []
        : ((jsonDecode(cursor) as Map)['pending'] as List).map((value) {
            final position = value as List;
            return (
              position[0] as int,
              position[1] as int,
              position[2] as String?,
            );
          }).toList();
    final retrying = _retry != null;
    if (_retry case final position?) {
      pending.remove(position);
      pending.insert(0, position);
      _retry = null;
    }
    while (pending.isNotEmpty) {
      if (cancel.cancelError case final error?) throw error;
      final batch = pending
          .take(retrying ? 1 : (refresh && page == 1 ? feeds.length : 3))
          .toList();
      pending.removeRange(0, batch.length);
      final results = await Future.wait(
        batch.map((position) async {
          final (index, sourcePage, sourceCursor) = position;
          final target = feeds[index];
          try {
            final feed = _sources
                .manifest(target.source)!
                .feeds
                .firstWhere((feed) => feed.key == target.feed);
            final result = await _sources.feed(
              target.source,
              target.feed,
              page: sourcePage,
              cursor: sourceCursor,
              options: feed.defaultOptions(),
              refresh: retrying || (refresh && sourcePage == 1),
              cancelToken: cancel,
            );
            return (result: result, error: null);
          } catch (error) {
            return (result: null, error: error.asSourceError);
          }
        }),
      );
      if (cancel.cancelError case final error?) throw error;
      final lists = Queue<(int, Iterator<WorkItem>)>();
      final failureUpdates = Map.of(_failures);
      for (var i = 0; i < results.length; i++) {
        final (result: result, error: error) = results[i];
        final (index, sourcePage, sourceCursor) = batch[i];
        final source = feeds[index].source;
        if (result == null) {
          // A timeout or a stale cache cannot establish that access returned.
          if (error != null &&
              error.code != 'CANCELLED' &&
              (error.status == 451 ||
                  failureUpdates[source]?.error.status != 451)) {
            failureUpdates[source] = (position: batch[i], error: error);
          }
          if (refresh &&
              page == 1 &&
              failureUpdates[source]?.error.status != 451) {
            lists.add((
              index,
              prior.where((item) => item.source == source).iterator,
            ));
          }
          continue;
        }
        if (result.staleCache) {
          failureUpdates.putIfAbsent(
            source,
            () =>
                (position: batch[i], error: SourceError('NETWORK', '刷新失败，请重试')),
          );
        } else {
          failureUpdates.remove(source);
        }
        if (result.hasNext &&
            !result.staleCache &&
            (result.cursor == null || result.cursor != sourceCursor)) {
          pending.add((index, sourcePage + 1, result.cursor));
        }
        final entries = result.items.isNotEmpty
            ? result.items
            : result.sections?.expand((section) => section.items) ??
                  const <WorkItem>[];
        lists.add((
          index,
          entries
              .where(
                (item) =>
                    item.id.isNotEmpty &&
                    _sources.kindOf(item) == MediaKind.video,
              )
              .iterator,
        ));
      }
      if (!mapEquals(_failures, failureUpdates)) {
        setState(() {
          _failures
            ..clear()
            ..addAll(failureUpdates);
        });
        _controller.setItemFilter(_showCard);
      }
      if (!retrying &&
          !(refresh && page == 1) &&
          results.every((entry) => entry.result == null)) {
        continue;
      }
      _ranks.startPage(refresh: refresh, page: page);
      final items = <WorkItem>[];
      while (lists.isNotEmpty) {
        final (index, entries) = lists.removeFirst();
        if (entries.moveNext()) {
          final item = entries.current;
          _ranks.add(item.uid, item.source, index);
          items.add(item);
          lists.addLast((index, entries));
        }
      }
      return WorkPage(
        items: items,
        page: page,
        hasNext: pending.isNotEmpty,
        cursor: pending.isEmpty
            ? null
            : jsonEncode({
                'request': page,
                'pending': [
                  for (final (i, p, c) in pending) [i, p, c],
                ],
              }),
      );
    }
    return WorkPage(items: [], page: page);
  }

  void _retrySource(_FeedPosition position) {
    if (_controller.loading) return;
    _retry = position;
    _controller.hasNext = true;
    unawaited(_controller.loadMore());
  }

  String _failureReason(SourceError error) {
    if (error.status == 451) return '${tr('访问受限')} · HTTP 451';
    final reason = error.diagnostics['reason'];
    if (error.code == 'TIMEOUT' ||
        error.status == 408 ||
        reason == 'CONNECT_TIMEOUT' ||
        reason == 'SEND_TIMEOUT' ||
        reason == 'RECEIVE_TIMEOUT') {
      return tr('请求超时');
    }
    return switch (error.code) {
      'PARSE' => tr('媒体数据无效'),
      'NETWORK' => tr('网络连接失败'),
      'BLOCKED' => tr('访问受限'),
      'LOGIN_REQUIRED' => tr('需要登录'),
      'CONFIRM_REQUIRED' || 'CLOUDFLARE' => tr('站点验证暂未完成'),
      _ =>
        error.status == null
            ? tr('加载失败')
            : '${tr('加载失败')} · HTTP ${error.status}',
    };
  }

  Widget _statusRow(String source) {
    final failure = _failures[source]!;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Gap.page),
      title: Text(_sources.manifest(source)?.name ?? source),
      subtitle: Text(_failureReason(failure.error)),
      trailing: TextButton(
        onPressed: _controller.loading
            ? null
            : () => _retrySource(failure.position),
        child: Text(tr('重试')),
      ),
    );
  }

  @override
  void didHaveMemoryPressure() => _resetPreload(clearVisible: false);

  void _resetPreload({bool clearVisible = true}) {
    _preloadTimer?.cancel();
    _preloadTimer = null;
    _preloadCancel?.cancel();
    _preloadCancel = null;
    _preloaded = const [];
    if (clearVisible) _visibleCards.clear();
  }

  void _scheduleCoverPreload() {
    if (_visibleCards.isEmpty) {
      _resetPreload();
      return;
    }
    _preloadTimer?.cancel();
    _preloadTimer = Timer(
      const Duration(milliseconds: 100),
      _preloadNextCovers,
    );
  }

  void _preloadNextCovers() {
    if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
    final items = _controller.items;
    final lastVisible = items.lastIndexWhere(
      (item) => _visibleCards.contains(item.uid),
    );
    final next = lastVisible < 0
        ? <WorkItem>[]
        : items
              .skip(lastVisible + 1)
              .take(2)
              .where((item) => Uri.tryParse(item.cover)?.scheme == 'https')
              .toList();
    final keys = [for (final item in next) (item.uid, item.cover)];
    if (listEquals(keys, _preloaded)) return;
    _preloaded = keys;
    _preloadCancel?.cancel();
    if (next.isEmpty) return;
    final cancel = _preloadCancel = CancelToken();
    unawaited(
      Future.wait(
        next.map((item) async {
          try {
            final preload = widget.preloadCover;
            if (preload != null) {
              await preload(item, cancel);
            } else {
              await ParkImage.url(
                item.source,
                item.cover,
              ).loadBytes(cancelToken: cancel, priority: ImagePriority.preload);
            }
          } catch (_) {
            // A preload failure must not affect the grid or the visible image.
          }
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget._latest.isEmpty && widget._popular.isEmpty) {
      return const SliverToBoxAdapter();
    }
    final controller = _controller;
    final feeds = _feeds(widget);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: OnVisible(
            key: ObjectKey(_controller),
            onVisible: (visible) {
              if (!visible || _started) return;
              setState(() => _started = true);
              unawaited(_controller.loadMore());
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  tr(switch (_order) {
                    _ExploreOrder.recommended => '推荐',
                    _ExploreOrder.visited => '常看站点',
                    _ when _usingPopular => '热门视频',
                    _ => '最新视频',
                  }),
                  padding: const EdgeInsets.fromLTRB(
                    Gap.page,
                    Gap.l,
                    Gap.page,
                    Gap.xs,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                  child: Wrap(
                    spacing: Gap.s,
                    children: [
                      if (widget._popular.isNotEmpty ||
                          widget.readHistory != null)
                        SelectionChip(
                          label: tr('最新'),
                          selected: _order == _ExploreOrder.latest,
                          onSelected: (_) => _selectOrder(_ExploreOrder.latest),
                        ),
                      if (widget._popular.isNotEmpty)
                        SelectionChip(
                          label: tr('热门'),
                          selected: _usingPopular,
                          onSelected: (_) =>
                              _selectOrder(_ExploreOrder.popular),
                        ),
                      if (widget.readHistory != null) ...[
                        SelectionChip(
                          label: tr('常看站点'),
                          selected: _order == _ExploreOrder.visited,
                          onSelected: (_) =>
                              _selectOrder(_ExploreOrder.visited),
                        ),
                        SelectionChip(
                          label: tr('推荐'),
                          selected: _recommend,
                          onSelected: (_) =>
                              _selectOrder(_ExploreOrder.recommended),
                        ),
                        if (_recommend) ...[
                          TextButton(
                            onPressed: _editTags,
                            child: Text(tr('偏好标签')),
                          ),
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const BlocklistPage(),
                              ),
                            ),
                            child: Text(tr('屏蔽标签')),
                          ),
                        ],
                      ],
                      SelectionChip(
                        label: tr('收藏的站点'),
                        selected: _favoritesOnly,
                        onSelected: (selected) {
                          setState(() {
                            _favoritesOnly = selected;
                            _computeRanking();
                            _restart();
                          });
                          _saveFilters();
                        },
                      ),
                      if (widget.watchCompleted != null)
                        SelectionChip(
                          label: tr('隐藏已看完的视频'),
                          selected: _hideCompleted,
                          onSelected: (selected) {
                            setState(() => _hideCompleted = selected);
                            _listenForCompletion();
                            _saveFilters();
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_started)
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final regular = <String>[];
              final restricted = <String>[];
              for (final feed in feeds) {
                final failure = _failures[feed.source];
                if (failure == null) continue;
                (failure.error.status == 451 ? restricted : regular).add(
                  feed.source,
                );
              }
              return SliverMainAxisGroup(
                slivers: [
                  if (controller.hasNext ||
                      controller.loading ||
                      controller.items.isNotEmpty ||
                      _failures.isEmpty)
                    PagedSliverGrid(
                      controller: controller,
                      kind: MediaKind.video,
                      showSource: true,
                      onCardVisibility: (item, visible) {
                        if (!mounted || !identical(controller, _controller)) {
                          return;
                        }
                        visible
                            ? _visibleCards.add(item.uid)
                            : _visibleCards.remove(item.uid);
                        _scheduleCoverPreload();
                      },
                    ),
                  if (regular.isNotEmpty || restricted.isNotEmpty)
                    SliverList.list(
                      children: [
                        for (final source in regular) _statusRow(source),
                        if (restricted.isNotEmpty)
                          SectionHeader(
                            tr('访问受限'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: Gap.page,
                            ),
                          ),
                        for (final source in restricted) _statusRow(source),
                      ],
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _personalization.removeListener(_filtersChanged);
    widget.historyChanges?.removeListener(_updateRanking);
    unawaited(_completion?.cancel());
    _resetPreload();
    _cancel.cancel();
    _controller.dispose();
    super.dispose();
  }
}
