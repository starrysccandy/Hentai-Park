import 'package:flutter/material.dart';

import '../../core/localization.dart';
import '../../core/settings.dart';
import '../../engine/source_manager.dart';
import '../nav.dart';
import '../theme.dart';
import '../widgets/common.dart';

bool isBrowsableSite(InstalledSource source) {
  final manifest = source.manifest;
  return manifest != null &&
      !manifest.metadataOnly &&
      !manifest.rankingOnly &&
      !manifest.reverseSearchOnly;
}

class SiteFavoriteButton extends StatelessWidget {
  const SiteFavoriteButton({
    super.key,
    required this.sourceKey,
    required this.name,
  });

  final String sourceKey;
  final String name;

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return ListenableBuilder(
      listenable: settings.watch(const {'favoriteSites'}),
      builder: (context, _) {
        final saved = settings.favoriteSites.contains(sourceKey);
        return IconButton(
          tooltip: tr(saved ? '取消收藏站点「{name}」' : '收藏站点「{name}」', {
            'name': name,
          }),
          isSelected: saved,
          icon: const Icon(Icons.star_border_rounded, size: 23),
          selectedIcon: Icon(Icons.star_rounded, color: context.colors.primary),
          onPressed: () => settings.setSiteFavorite(sourceKey, !saved),
        );
      },
    );
  }
}

/// Lightweight shortcuts: opening Discovery never fetches a feed for a favorite.
class FavoriteSites extends StatelessWidget {
  const FavoriteSites({super.key, required this.sourceManager, this.onManage});

  final SourceManager sourceManager;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final onHome = onManage != null;
    return ListenableBuilder(
      listenable: Listenable.merge([
        sourceManager,
        settings.watch(const {'favoriteSites', 'homeDimension', 'homeMedia'}),
      ]),
      builder: (context, _) {
        final available = {
          for (final source in sourceManager.displayEnabled.where(
            isBrowsableSite,
          ))
            if (!onHome || settings.homeIncludes(source.manifest!.category))
              source.key: source,
        };
        if (available.isEmpty) return const SizedBox.shrink();
        final favorites = [
          for (final key in settings.favoriteSites) ?available[key],
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              tr('收藏的站点'),
              leading: Icon(
                Icons.star_rounded,
                color: context.colors.primary,
                size: 22,
              ),
              padding: const EdgeInsets.fromLTRB(
                Gap.page,
                Gap.m,
                Gap.page,
                Gap.xs,
              ),
              titleStyle: ParkText.serif(
                context.text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
              emphasizeTrailing: false,
              trailing: onHome
                  ? TextButton(
                      onPressed: onManage,
                      child: Text(tr(favorites.isEmpty ? '添加' : '编辑')),
                    )
                  : null,
            ),
            if (favorites.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                child: Row(
                  spacing: Gap.s,
                  children: [
                    for (final site in favorites)
                      InputChip(
                        key: ValueKey(site.key),
                        avatar: ExcludeSemantics(
                          child: SourceAvatar(site.key, size: 24),
                        ),
                        label: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            site.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        onPressed: () => Nav.openSource(context, site.key),
                        onDeleted: onHome
                            ? null
                            : () => settings.setSiteFavorite(site.key, false),
                        deleteButtonTooltipMessage: tr('取消收藏站点「{name}」', {
                          'name': site.name,
                        }),
                        deleteIcon: const Icon(Icons.close_rounded, size: 18),
                      ),
                  ],
                ),
              )
            else if (!onHome)
              PageGutter(
                child: Text(
                  tr('点击站点旁的星标，即可在这里快速打开它。'),
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
