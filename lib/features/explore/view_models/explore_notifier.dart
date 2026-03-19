// lib/features/explore/view_models/explore_notifier.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heylo/features/auth/view_model/notifiers/auth_notifier.dart';

import '../../../core/supabase/supabase_client.dart';
import '../models/explore_models.dart';
import '../repositories/explore_repo.dart';

final exploreRepoProvider = Provider(
  (ref) => ExploreRepo(SupabaseDbAuthRepoClient.instance),
);

final communitiesProvider = FutureProvider<List<CommunityModel>>((ref) {
  return ref.watch(exploreRepoProvider).fetchCommunities();
});

final marketplaceProvider = FutureProvider<List<MarketplaceAppModel>>((ref) {
  return ref.watch(exploreRepoProvider).fetchMarketplaceApps();
});

class ExploreSearchQuery extends Notifier<String> {
  @override
  String build() => '';

  @override
  set state(String value) => super.state = value;
}

final exploreSearchQueryProvider = NotifierProvider<ExploreSearchQuery, String>(
  ExploreSearchQuery.new,
);

final filteredMarketplaceProvider =
    Provider<AsyncValue<List<MarketplaceAppModel>>>((ref) {
      final appsAsync = ref.watch(marketplaceProvider);
      final query = ref.watch(exploreSearchQueryProvider).toLowerCase();

      if (query.isEmpty) return appsAsync;

      return appsAsync.whenData((apps) {
        return apps.where((app) {
          return app.name.toLowerCase().contains(query) ||
              app.category.toLowerCase().contains(query) ||
              app.developer.toLowerCase().contains(query);
        }).toList();
      });
    });

final filteredCommunitiesProvider = Provider<AsyncValue<List<CommunityModel>>>((
  ref,
) {
  final commsAsync = ref.watch(communitiesProvider);
  final query = ref.watch(exploreSearchQueryProvider).toLowerCase();

  if (query.isEmpty) return commsAsync;

  return commsAsync.whenData((comms) {
    return comms.where((c) {
      return c.name.toLowerCase().contains(query) ||
          (c.description?.toLowerCase().contains(query) ?? false) ||
          c.category.toLowerCase().contains(query);
    }).toList();
  });
});

final filteredStickersProvider = Provider<AsyncValue<List<StickerPackModel>>>((
  ref,
) {
  final stickersAsync = ref.watch(stickersProvider);
  final query = ref.watch(exploreSearchQueryProvider).toLowerCase();

  if (query.isEmpty) return stickersAsync;

  return stickersAsync.whenData((packs) {
    return packs.where((p) {
      return p.name.toLowerCase().contains(query) ||
          p.author.toLowerCase().contains(query);
    }).toList();
  });
});

final stickersProvider = FutureProvider<List<StickerPackModel>>((ref) {
  return ref.watch(exploreRepoProvider).fetchStickerPacks();
});

final themesProvider = FutureProvider<List<ThemePresetModel>>((ref) {
  return ref.watch(exploreRepoProvider).fetchThemePresets();
});

final installedAppsProvider = FutureProvider<List<String>>((ref) {
  final repo = ref.watch(exploreRepoProvider);
  final userId = ref.watch(authProvider).userId;
  if (userId == null) return [];
  return repo.fetchInstalledApps(userId);
});
