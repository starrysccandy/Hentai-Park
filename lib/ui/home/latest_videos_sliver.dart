import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/localization.dart';
import '../../core/models.dart';
import '../../engine/source_manager.dart';
import '../kit/kit.dart';
import '../widgets/on_visible.dart';
import '../widgets/paged_grid.dart';

typedef _SiteFeed = ({String source, String feed, String revision});

_SiteFeed? _latestFeed(InstalledSource source) {
  final manifest = source.manifest!;
  if (manifest.kind != MediaKind.video ||
      manifest.category == SourceCategory.live ||
      manifest.metadataOnly ||
      manifest.rankingOnly ||
      manifest.reverseSearchOnly) {
    return null;
  }
  final keys = switch (source.key) {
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

class LatestVideosSliver extends StatefulWidget {
  LatestVideosSliver({
    super.key,
    required this.sourceManager,
    required Iterable<InstalledSource> sources,
    required this.showBlocked,
  }) : _feeds = sources.map(_latestFeed).nonNulls.toList(growable: false);

  final SourceManager sourceManager;
  final List<_SiteFeed> _feeds;
  final bool showBlocked;

  @override
  State<LatestVideosSliver> createState() => LatestVideosSliverState();
}

class LatestVideosSliverState extends State<LatestVideosSliver> {
  SourceManager get _sources => widget.sourceManager;
  CancelToken _cancel = CancelToken();
  late PagedController _controller = _createController();
  bool _started = false;

  PageLoader _loader({bool refresh = false}) {
    final feeds = widget._feeds;
    final cancel = _cancel;
    return (page, cursor) =>
        _loadPage(feeds, page, cursor, cancel, refresh: refresh);
  }

  PagedController _createController() =>
      PagedController(_loader(), source: '')..showBlocked = widget.showBlocked;

  @override
  void didUpdateWidget(LatestVideosSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sourceManager != oldWidget.sourceManager ||
        !setEquals(widget._feeds.toSet(), oldWidget._feeds.toSet())) {
      _cancel.cancel();
      _cancel = CancelToken();
      _controller.dispose();
      _controller = _createController();
      _started = false;
    } else if (widget.showBlocked != oldWidget.showBlocked) {
      _controller.setVisibility(blocked: widget.showBlocked);
    }
  }

  Future<void> refresh() async {
    if (!_started) return;
    _cancel.cancel();
    _cancel = CancelToken();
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
    final List<(int, int, String?)> pending = cursor == null
        ? [for (var i = 0; i < feeds.length; i++) (i, 1, null)]
        : (jsonDecode(cursor) as List).map((value) {
            final position = value as List;
            return (
              position[0] as int,
              position[1] as int,
              position[2] as String?,
            );
          }).toList();
    var failed = false;
    while (pending.isNotEmpty) {
      if (cancel.cancelError case final error?) throw error;
      final batch = pending.take(3).toList();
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
            return await _sources.feed(
              target.source,
              target.feed,
              page: sourcePage,
              cursor: sourceCursor,
              options: feed.defaultOptions(),
              refresh: refresh && sourcePage == 1,
              cancelToken: cancel,
            );
          } catch (_) {
            failed = true;
            return null;
          }
        }),
      );
      if (cancel.cancelError case final error?) throw error;
      if (results.nonNulls.isEmpty) continue;
      final lists = Queue<Iterator<WorkItem>>();
      for (var i = 0; i < results.length; i++) {
        final result = results[i];
        if (result == null) continue;
        final (index, sourcePage, sourceCursor) = batch[i];
        if (result.hasNext &&
            !result.staleCache &&
            (result.cursor == null || result.cursor != sourceCursor)) {
          pending.add((index, sourcePage + 1, result.cursor));
        }
        final entries = result.items.isNotEmpty
            ? result.items
            : result.sections?.expand((section) => section.items) ??
                  const <WorkItem>[];
        lists.add(
          entries
              .where(
                (item) =>
                    item.id.isNotEmpty &&
                    _sources.kindOf(item) == MediaKind.video,
              )
              .iterator,
        );
      }
      final items = <WorkItem>[];
      while (lists.isNotEmpty) {
        final entries = lists.removeFirst();
        if (entries.moveNext()) {
          items.add(entries.current);
          lists.addLast(entries);
        }
      }
      return WorkPage(
        items: items,
        page: page,
        hasNext: pending.isNotEmpty,
        cursor: pending.isEmpty
            ? null
            : jsonEncode([
                for (final (i, p, c) in pending) [i, p, c],
              ]),
      );
    }
    if (failed) throw SourceError('FEED', '刷新失败，请重试');
    return WorkPage(items: [], page: page);
  }

  @override
  Widget build(BuildContext context) {
    if (widget._feeds.isEmpty) return const SliverToBoxAdapter();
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
            child: SectionHeader(
              tr('最新视频'),
              padding: const EdgeInsets.fromLTRB(
                Gap.page,
                Gap.l,
                Gap.page,
                Gap.xs,
              ),
            ),
          ),
        ),
        if (_started)
          PagedSliverGrid(
            controller: _controller,
            kind: MediaKind.video,
            showSource: true,
          ),
      ],
    );
  }

  @override
  void dispose() {
    _cancel.cancel();
    _controller.dispose();
    super.dispose();
  }
}
