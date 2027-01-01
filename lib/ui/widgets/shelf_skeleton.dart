import 'package:flutter/material.dart';

import '../../core/localization.dart';
import '../kit/kit.dart';
import 'cover_tile.dart';
import 'source_network_hint.dart';

class ShelfSkeleton extends StatelessWidget {
  const ShelfSkeleton({
    super.key,
    required this.aspect,
    this.width,
    this.count = 6,
    this.source,
    this.imageOnly = false,
  });
  final double aspect;
  final double? width;
  final int count;
  final bool imageOnly;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final width = this.width ?? (aspect > 1 ? 200.0 : 112.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: tr('加载中…'),
          excludeSemantics: true,
          child: SizedBox(
            height: width / aspect + (imageOnly ? 0 : cardTextExtent(context)),
            child: PageGutter(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                itemCount: count,
                separatorBuilder: (_, _) => const SizedBox(width: Gap.m),
                itemBuilder: (_, _) => SizedBox(
                  width: width,
                  child: CoverTileSkeleton(
                    aspect: aspect,
                    imageOnly: imageOnly,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (source case final key?) SourceNetworkHint(source: key),
      ],
    );
  }
}
