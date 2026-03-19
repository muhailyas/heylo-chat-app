// lib/features/explore/view_models/community_chat_notifier.dart

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_client.dart';
import '../../auth/view_model/notifiers/auth_notifier.dart';
import 'community_notifier.dart';

// StreamProvider handles history + real-time updates automatically
final communityChatProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>((ref, channelId) {
      // Real-time stream
      return SupabaseDbAuthRepoClient.instance
          .from('community_messages')
          .stream(primaryKey: ['id'])
          .eq('channel_id', channelId)
          .order('created_at', ascending: false)
          .map((data) => List<Map<String, dynamic>>.from(data));
    });

// For sending messages
final communityChatActionsProvider = Provider(
  (ref) => CommunityChatActions(ref),
);

class CommunityChatActions {
  final Ref _ref;
  CommunityChatActions(this._ref);

  Future<void> sendMessage(
    String channelId,
    String content, {
    String? replyToId,
  }) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return;

    await _ref
        .read(communityRepoProvider)
        .sendChannelMessage(
          channelId: channelId,
          senderId: userId,
          content: content,
          replyToId: replyToId,
        );
  }

  Future<void> sendImage(
    File file,
    String channelId, {
    String? replyToId,
  }) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return;
    await _ref
        .read(communityRepoProvider)
        .sendImage(
          channelId: channelId,
          senderId: userId,
          file: file,
          replyToId: replyToId,
        );
  }

  Future<void> sendVoice(
    File file,
    Duration duration,
    String channelId, {
    String? replyToId,
  }) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return;
    await _ref
        .read(communityRepoProvider)
        .sendVoice(
          channelId: channelId,
          senderId: userId,
          file: file,
          duration: duration,
          replyToId: replyToId,
        );
  }

  Future<void> sendFile(
    File file,
    String channelId, {
    String? replyToId,
  }) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return;
    await _ref
        .read(communityRepoProvider)
        .sendFile(
          channelId: channelId,
          senderId: userId,
          file: file,
          replyToId: replyToId,
        );
  }

  Future<void> toggleReaction(String messageId, String emoji) async {
    final userId = _ref.read(authProvider).userId;
    if (userId == null) return;
    await _ref
        .read(communityRepoProvider)
        .toggleReaction(messageId: messageId, userId: userId, emoji: emoji);
  }
}
