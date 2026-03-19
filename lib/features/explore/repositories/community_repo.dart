// lib/features/explore/repositories/community_repo.dart

import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/community_models.dart';

class CommunityRepo {
  final SupabaseClient _client;

  CommunityRepo(this._client);

  // 1. Fetch Communities with joined MyRole info
  Future<List<Community>> fetchCommunities({String? userId}) async {
    // We select all communities.
    // To get the calling user's role without filtering out other communities,
    // we fetch membership info if it exists for them.
    final query = _client.from('communities').select('''
      *,
      members:community_members(role)
    ''');

    if (userId != null) {
      // NOTE: Filter on nested join might filter the parent rows in some Postgrest versions.
      // For a robust 'Explore' view, we fetch all and handle role mapping in model.
      // query.eq('community_members.user_id', userId);
    }

    final response = await query.order('member_count', ascending: false);
    return (response as List)
        .map((e) => Community.fromJson(e, myUserId: userId))
        .toList();
  }

  // 2. Fetch Detailed Community with Channels
  Future<Map<String, dynamic>> fetchCommunityDetails(
    String communityId, {
    String? userId,
  }) async {
    final query = _client
        .from('communities')
        .select('''
      *,
      channels:community_channels(*),
      members:community_members(role)
    ''')
        .eq('id', communityId);

    if (userId != null) {
      query.eq('community_members.user_id', userId);
    }

    final response = await query.single();
    return response;
  }

  // 3. User Actions
  Future<bool> joinCommunity(String userId, String communityId) async {
    try {
      await _client.from('community_members').insert({
        'community_id': communityId,
        'user_id': userId,
        'role': 'member',
      });
      return true;
    } catch (e) {
      print('[CommunityRepo] Join error: $e');
      return false;
    }
  }

  Future<void> leaveCommunity(String userId, String communityId) async {
    await _client
        .from('community_members')
        .delete()
        .eq('community_id', communityId)
        .eq('user_id', userId);
  }

  // 4. Admin & Creation Actions
  Future<String?> createCommunity({
    required String creatorId,
    required String name,
    String? description,
    String? category,
    String? avatarUrl,
    String? bannerUrl,
  }) async {
    try {
      // 1. Create the community
      final commResponse = await _client
          .from('communities')
          .insert({
            'name': name,
            'description': description,
            'category': category ?? 'General',
            'avatar_url': avatarUrl,
            'banner_url': bannerUrl,
            'creator_id': creatorId,
            'is_public': true,
          })
          .select('id')
          .single();

      final communityId = commResponse['id'] as String;

      // 2. Add creator as owner
      await _client.from('community_members').insert({
        'community_id': communityId,
        'user_id': creatorId,
        'role': 'owner',
      });

      // 3. Create default channels
      await createChannel(
        communityId: communityId,
        name: 'General',
        type: 'text',
        description: 'Main discussion channel',
      );

      await createChannel(
        communityId: communityId,
        name: 'Announcements',
        type: 'announcement',
        description: 'Official community updates',
      );

      return communityId;
    } catch (e) {
      print('[CommunityRepo] Create error: $e');
      return null;
    }
  }

  Future<void> deleteCommunity(String communityId) async {
    await _client.from('communities').delete().eq('id', communityId);
  }

  Future<void> updateCommunity({
    required String communityId,
    required String name,
    String? description,
    String? category,
    String? avatarUrl,
    String? bannerUrl,
  }) async {
    await _client
        .from('communities')
        .update({
          'name': name,
          'description': description,
          'category': category,
          'avatar_url': avatarUrl,
          'banner_url': bannerUrl,
        })
        .eq('id', communityId);
  }

  Future<void> createChannel({
    required String communityId,
    required String name,
    required String type,
    String? description,
  }) async {
    await _client.from('community_channels').insert({
      'community_id': communityId,
      'name': name,
      'type': type,
      'description': description,
    });
  }

  Future<void> updateChannel({
    required String channelId,
    required String name,
    required String type,
    String? description,
  }) async {
    await _client
        .from('community_channels')
        .update({'name': name, 'type': type, 'description': description})
        .eq('id', channelId);
  }

  Future<void> deleteChannel(String channelId) async {
    await _client.from('community_channels').delete().eq('id', channelId);
  }

  Future<String?> uploadImage(File file, String path) async {
    try {
      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${path.split('/').last}';

      await _client.storage
          .from('communities')
          .upload(
            fileName,
            file,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
          );

      return _client.storage.from('communities').getPublicUrl(fileName);
    } catch (e) {
      print('[CommunityRepo] Upload error: $e');
      return null;
    }
  }

  Future<String> _uploadMedia(File file, String channelId) async {
    final ext = file.path.split('.').last;
    final path =
        'channels/$channelId/${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _client.storage
        .from('communities')
        .upload(path, file, fileOptions: const FileOptions(upsert: false));

    return _client.storage.from('communities').getPublicUrl(path);
  }

  // 5. Messaging (Realtime handled in Notifier)
  Future<List<Map<String, dynamic>>> fetchChannelHistory(
    String channelId, {
    int limit = 50,
  }) async {
    final response = await _client
        .from('community_messages')
        .select('''
          *,
          sender:users(name, avatar_url)
        ''')
        .eq('channel_id', channelId)
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> sendChannelMessage({
    required String channelId,
    required String senderId,
    required String content,
    String type = 'text',
    String? mediaUrl,
    String? replyToId,
    int? durationMs,
  }) async {
    final Map<String, dynamic> data = {
      'channel_id': channelId,
      'sender_id': senderId,
      'content': content,
      'type': type,
      'media_url': mediaUrl,
      'reply_to_id': replyToId,
    };

    if (durationMs != null) {
      data['duration_ms'] = durationMs;
    }

    await _client.from('community_messages').insert(data);
  }

  Future<void> sendImage({
    required String channelId,
    required String senderId,
    required File file,
    String? replyToId,
  }) async {
    final url = await _uploadMedia(file, channelId);
    await sendChannelMessage(
      channelId: channelId,
      senderId: senderId,
      content: 'Photo',
      type: 'image',
      mediaUrl: url,
      replyToId: replyToId,
    );
  }

  Future<void> sendVoice({
    required String channelId,
    required String senderId,
    required File file,
    required Duration duration,
    String? replyToId,
  }) async {
    final url = await _uploadMedia(file, channelId);
    await sendChannelMessage(
      channelId: channelId,
      senderId: senderId,
      content: 'Voice message',
      type: 'voice',
      mediaUrl: url,
      durationMs: duration.inMilliseconds,
      replyToId: replyToId,
    );
  }

  Future<void> sendFile({
    required String channelId,
    required String senderId,
    required File file,
    String? replyToId,
  }) async {
    final name = file.path.split('/').last;
    final url = await _uploadMedia(file, channelId);
    await sendChannelMessage(
      channelId: channelId,
      senderId: senderId,
      content: name,
      type: 'file',
      mediaUrl: url,
      replyToId: replyToId,
    );
  }

  Future<void> toggleReaction({
    required String messageId,
    required String userId,
    required String emoji,
  }) async {
    final res = await _client
        .from('community_messages')
        .select('reactions')
        .eq('id', messageId)
        .maybeSingle();

    final Map<String, dynamic> rawMap =
        res?['reactions'] as Map<String, dynamic>? ?? {};
    final Map<String, List<String>> reactions = {};

    rawMap.forEach((key, value) {
      if (value is List) {
        reactions[key] = List<String>.from(value.map((e) => e.toString()));
      }
    });

    final usersInTarget = reactions[emoji] ?? [];
    final bool wasReacted = usersInTarget.contains(userId);

    reactions.forEach((key, users) {
      users.remove(userId);
    });

    if (!wasReacted) {
      if (reactions[emoji] == null) reactions[emoji] = [];
      reactions[emoji]!.add(userId);
    }

    reactions.removeWhere((key, users) => users.isEmpty);

    await _client
        .from('community_messages')
        .update({'reactions': reactions})
        .eq('id', messageId);
  }
}
