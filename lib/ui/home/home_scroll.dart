import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../core/models.dart';

typedef HomeScrollScope = ({
  ContentDimension dimension,
  ContentMedia media,
  String dataSavingMode,
  bool showBlocked,
});

/// The tab stack retains one controller per destination. Filters and display
/// modes can reset that destination's position as its shelves change.
class HomeScrollController extends ScrollController {
  HomeScrollController() : super(keepScrollOffset: false);

  HomeScrollScope? _scope;

  void updateScope(HomeScrollScope scope) {
    final old = _scope;
    if (old == scope) return;
    _scope = scope;
    if (old == null || !hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scope == _scope && hasClients && offset > 0) jumpTo(0);
    });
  }

  @override
  void dispose() {
    _scope = null;
    super.dispose();
  }
}

/// 浏览下方推荐时，“继续看”首次出现或卡片变高，不应挪动正在看的位置。
class HomeHistorySliver extends SliverToBoxAdapter {
  const HomeHistorySliver({super.key, required super.child});

  @override
  RenderSliverToBoxAdapter createRenderObject(BuildContext context) =>
      _RenderHomeHistory();
}

class _RenderHomeHistory extends RenderSliverToBoxAdapter {
  double? _extent;

  @override
  void performLayout() {
    final previous = _extent;
    super.performLayout();
    final extent = _extent = geometry!.scrollExtent;
    if (previous != null &&
        extent != previous &&
        constraints.scrollOffset > 0 &&
        constraints.scrollOffset >= previous) {
      geometry = SliverGeometry(scrollOffsetCorrection: extent - previous);
    }
  }
}

/// 相邻推荐栏会独立加载。保留视口首行相对于顶部的位置，同时保留惰性布局。
class HomeShelfList extends SliverList {
  HomeShelfList({super.key, required List<Widget> children})
    : super(delegate: SliverChildListDelegate(children));

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _RenderHomeShelves(childManager: context as SliverMultiBoxAdaptorElement);
}

class _RenderHomeShelves extends RenderSliverList {
  _RenderHomeShelves({required super.childManager});

  bool _frameworkCorrected = false;

  @override
  void performLayout() {
    // A framework correction may leave following children with stale offsets
    // until the viewport retries layout at the corrected position.
    final followsFrameworkCorrection = _frameworkCorrected;
    RenderBox? anchor;
    double? previous;
    for (var row = firstChild; row != null; row = childAfter(row)) {
      final start = childScrollOffset(row);
      if (start == null || start > constraints.scrollOffset) break;
      if (row.hasSize && start + row.size.height > constraints.scrollOffset) {
        anchor = row;
        previous = start;
        break;
      }
    }

    super.performLayout();
    _frameworkCorrected = geometry!.scrollOffsetCorrection != null;
    if (anchor == null ||
        anchor.parent != this ||
        _frameworkCorrected ||
        followsFrameworkCorrection) {
      return;
    }
    final data = anchor.parentData! as SliverMultiBoxAdaptorParentData;
    final start = data.layoutOffset;
    if (!data.keptAlive && start != null && start != previous) {
      geometry = SliverGeometry(scrollOffsetCorrection: start - previous!);
    }
  }
}
