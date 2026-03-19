// lib/features/explore/view_models/community_notifier.dart

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_client.dart';
import '../../auth/view_model/notifiers/auth_notifier.dart';
import '../models/community_models.dart';
import '../repositories/community_repo.dart';
import 'explore_notifier.dart';

final communityRepoProvider = Provider(
  (ref) => CommunityRepo(SupabaseDbAuthRepoClient.instance),
);

// 1. Fetch all Communities
final allCommunitiesProvider = FutureProvider<List<Community>>((ref) async {
  final user = ref.watch(authProvider);
  return ref.watch(communityRepoProvider).fetchCommunities(userId: user.userId);
});

final joinedCommunitiesProvider = FutureProvider<List<Community>>((ref) async {
  final allAsync = ref.watch(allCommunitiesProvider);
  return allAsync.when(
    data: (list) => list.where((c) => c.myRole != null).toList(),
    loading: () => [],
    error: (_, __) => [],
  );
});

final filteredAllCommunitiesProvider = Provider<AsyncValue<List<Community>>>((
  ref,
) {
  final communitiesAsync = ref.watch(allCommunitiesProvider);
  final query = ref.watch(exploreSearchQueryProvider).toLowerCase();

  return communitiesAsync.whenData((communities) {
    if (query.isEmpty) return communities;
    return communities.where((c) {
      return c.name.toLowerCase().contains(query) ||
          (c.description?.toLowerCase().contains(query) ?? false) ||
          c.category.toLowerCase().contains(query);
    }).toList();
  });
});

final filteredJoinedCommunitiesProvider = Provider<AsyncValue<List<Community>>>(
  (ref) {
    final joinedAsync = ref.watch(joinedCommunitiesProvider);
    final query = ref.watch(exploreSearchQueryProvider).toLowerCase();

    return joinedAsync.whenData((communities) {
      if (query.isEmpty) return communities;
      return communities.where((c) {
        return c.name.toLowerCase().contains(query) ||
            (c.category.toLowerCase().contains(query));
      }).toList();
    });
  },
);

// 2. Fetch Single Community Detail
final communityDetailProvider = FutureProvider.family<Community, String>((
  ref,
  id,
) async {
  final user = ref.watch(authProvider);
  final data = await ref
      .watch(communityRepoProvider)
      .fetchCommunityDetails(id, userId: user.userId);
  return Community.fromJson(data, myUserId: user.userId);
});

// 3. Community Channels
final communityChannelsProvider =
    FutureProvider.family<List<CommunityChannel>, String>((
      ref,
      communityId,
    ) async {
      final data = await ref
          .watch(communityRepoProvider)
          .fetchCommunityDetails(communityId);
      final channelsRaw = data['channels'] as List? ?? [];
      return channelsRaw.map((e) => CommunityChannel.fromJson(e)).toList();
    });

// 4. Community Actions (Join/Leave)
final communityActionsProvider = Provider((ref) => CommunityActions(ref));

class CommunityActions {
  final Ref _ref;
  CommunityActions(this._ref);

  CommunityRepo get _repo => _ref.read(communityRepoProvider);

  Future<bool> join(String communityId) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return false;

    final success = await _repo.joinCommunity(userId, communityId);
    if (success) {
      _ref.invalidate(communityDetailProvider(communityId));
      _ref.invalidate(allCommunitiesProvider);
    }
    return success;
  }

  Future<void> leave(String communityId) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return;

    await _repo.leaveCommunity(userId, communityId);
    _ref.invalidate(communityDetailProvider(communityId));
    _ref.invalidate(allCommunitiesProvider);
  }

  Future<String?> createCommunity({
    required String name,
    String? description,
    String? category,
    String? bannerUrl,
  }) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return null;

    final communityId = await _repo.createCommunity(
      creatorId: userId,
      name: name,
      description: description,
      category: category,
      bannerUrl: bannerUrl,
    );

    if (communityId != null) {
      _ref.invalidate(allCommunitiesProvider);
    }
    return communityId;
  }

  Future<void> deleteCommunity(String communityId) async {
    await _repo.deleteCommunity(communityId);
    _ref.invalidate(allCommunitiesProvider);
  }

  Future<void> updateCommunity({
    required String communityId,
    required String name,
    String? description,
    String? category,
    String? avatarUrl,
    String? bannerUrl,
  }) async {
    await _repo.updateCommunity(
      communityId: communityId,
      name: name,
      description: description,
      category: category,
      avatarUrl: avatarUrl,
      bannerUrl: bannerUrl,
    );
    _ref.invalidate(communityDetailProvider(communityId));
    _ref.invalidate(allCommunitiesProvider);
  }

  Future<void> createChannel({
    required String communityId,
    required String name,
    required String type,
    String? description,
  }) async {
    await _repo.createChannel(
      communityId: communityId,
      name: name,
      type: type,
      description: description,
    );
    _ref.invalidate(communityChannelsProvider(communityId));
    _ref.invalidate(communityDetailProvider(communityId));
  }

  Future<void> updateChannel({
    required String communityId,
    required String channelId,
    required String name,
    required String type,
    String? description,
  }) async {
    await _repo.updateChannel(
      channelId: channelId,
      name: name,
      type: type,
      description: description,
    );
    _ref.invalidate(communityChannelsProvider(communityId));
    _ref.invalidate(communityDetailProvider(communityId));
  }

  Future<void> deleteChannel({
    required String communityId,
    required String channelId,
  }) async {
    await _repo.deleteChannel(channelId);
    _ref.invalidate(communityChannelsProvider(communityId));
    _ref.invalidate(communityDetailProvider(communityId));
  }

  Future<String?> uploadImage(File file, String path) async {
    return _repo.uploadImage(file, path);
  }
}
