// lib/features/explore/repositories/explore_repo.dart

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/explore_models.dart';

class ExploreRepo {
  final SupabaseClient _client;

  ExploreRepo(this._client);

  Future<List<CommunityModel>> fetchCommunities() async {
    final response = await _client
        .from('groups')
        .select()
        .eq('is_community', true)
        .order('member_count', ascending: false);
    return (response as List).map((e) => CommunityModel.fromJson(e)).toList();
  }

  Future<List<MarketplaceAppModel>> fetchMarketplaceApps() async {
    try {
      final response = await _client.from('marketplace_apps').select();
      return (response as List)
          .map((e) => MarketplaceAppModel.fromJson(e))
          .toList();
    } catch (e) {
      print('[ExploreRepo] Error fetching marketplace: $e');
      return [];
    }
  }

  Future<List<StickerPackModel>> fetchStickerPacks() async {
    try {
      final response = await _client.from('sticker_packs').select();
      return (response as List)
          .map((e) => StickerPackModel.fromJson(e))
          .toList();
    } catch (e) {
      print('[ExploreRepo] Error fetching stickers: $e');
      return [];
    }
  }

  Future<List<ThemePresetModel>> fetchThemePresets() async {
    try {
      final response = await _client.from('theme_presets').select();
      return (response as List)
          .map((e) => ThemePresetModel.fromJson(e))
          .toList();
    } catch (e) {
      print('[ExploreRepo] Error fetching themes: $e');
      return [];
    }
  }

  Future<bool> joinCommunity(String userId, String communityId) async {
    try {
      // 1. Check if group entry exists for this community
      final groupCheck = await _client
          .from('groups')
          .select('id')
          .eq('id', communityId)
          .maybeSingle();

      if (groupCheck == null) {
        // 2. Fetch community details to create the group mirror
        final commData = await _client
            .from('communities')
            .select()
            .eq('id', communityId)
            .single();

        // 3. Insert into groups table to allow messaging
        // We force the ID to match the community ID
        await _client.from('groups').insert({
          'id': communityId,
          'name': commData['name'],
          'avatar_url': commData['avatar_url'],
          'created_by': userId, // The user joining triggers the group creation
          // Add 'type' or similar if your schema supports distinguishing communities
        });
      }

      // 4. Add Member
      await _client.from('group_members').upsert({
        'group_id': communityId,
        'user_id': userId,
        'role': 'member',
      });
      return true;
    } catch (e) {
      print('[ExploreRepo] Error joining community: $e');
      return false;
    }
  }

  Future<List<String>> fetchInstalledApps(String userId) async {
    try {
      final response = await _client
          .from('user_apps')
          .select('app_id')
          .eq('user_id', userId);
      return (response as List).map((e) => e['app_id'] as String).toList();
    } catch (e) {
      print('[ExploreRepo] Error fetching installed apps: $e');
      return [];
    }
  }

  Future<bool> installApp(String userId, String appId) async {
    try {
      await _client.from('user_apps').upsert({
        'user_id': userId,
        'app_id': appId,
      });
      return true;
    } catch (e) {
      print('[ExploreRepo] Error installing app: $e');
      return false;
    }
  }

  Future<bool> uninstallApp(String userId, String appId) async {
    try {
      await _client
          .from('user_apps')
          .delete()
          .eq('user_id', userId)
          .eq('app_id', appId);
      return true;
    } catch (e) {
      print('[ExploreRepo] Error uninstalling app: $e');
      return false;
    }
  }

  // Check if user is already a member of the community (group)
  Future<bool> isCommunityMember(String userId, String communityId) async {
    try {
      final response = await _client
          .from('group_members')
          .select('id')
          .eq('group_id', communityId)
          .eq('user_id', userId)
          .maybeSingle();
      return response != null;
    } catch (e) {
      // If error (e.g. table doesn't exist yet or network), assume false
      return false;
    }
  }
}
