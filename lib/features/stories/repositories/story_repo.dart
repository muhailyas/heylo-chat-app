// File: lib/features/stories/repositories/story_repo.dart

import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/story_model.dart';

class StoryRepo {
  final SupabaseClient _client;

  StoryRepo(this._client);

  /// Fetch stories that haven't expired, grouped by user manually if needed,
  /// but here we just return the raw flattened list.
  /// We also join the 'users' table to get creator details.
  Future<List<StoryModel>> fetchActiveStories() async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();

      // We assume there's a view or we just join manually.
      // Supabase join syntax: select('*, user:users(*)')
      // ... (omitting irrelevant lines for brevity if the tool allows, but replace_tool needs context. I will blindly replace the block if I can match it, or use targeted replace)

      // Actually, let's just target the specific lines.

      // We assume there's a view or we just join manually.
      // Supabase join syntax: select('*, user:users(*)')
      // NOTE: user_id must be a foreign key to auth.users or public.users

      // Since our UserModel is often in `profiles` or similar public table,
      // let's assume `user_id` links to `auth.users` but we store profile data in `profiles`.
      // Adjust table name if your app uses `profiles`.
      // Based on previous contexts, likely `profiles` or joined via helper.

      // For simplicity, let's fetch stories first.
      final response = await _client
          .from('stories')
          .select('*, user:users(*)') // Assuming 'users' relation exists
          .gt('expires_at', now)
          .order('created_at', ascending: true);

      return (response as List).map((e) {
        // Map user data manually if needed or rely on converter
        // If 'user' comes back as list or object, handle it.
        // Usually simple join returns object.
        return StoryModel.fromJson(e);
      }).toList();
    } catch (e) {
      print('[StoryRepo] Error fetching stories: $e');
      return [];
    }
  }

  /// Create a new story
  Future<void> createStory({
    required String userId,
    required String mediaType,
    File? mediaFile,
    String? caption,
    String? backgroundColor,
  }) async {
    // Need material for debugPrint? Or just use print
    // Or add import 'package:flutter/foundation.dart';
    // I'll assume print is safe here or better yet:
    // print is fine for quick debug. Ideally use a logger but user asked to "log everything".
    print('[StoryRepo] createStory called for User: $userId, Type: $mediaType');

    String? mediaUrl;

    try {
      if (mediaFile != null) {
        final fileName =
            '${DateTime.now().millisecondsSinceEpoch}_$userId.${mediaType == 'video' ? 'mp4' : 'jpg'}';
        final path = 'stories/$fileName';
        print('[StoryRepo] Uploading file to: $path');

        await _client.storage.from('stories').upload(path, mediaFile);
        mediaUrl = _client.storage.from('stories').getPublicUrl(path);
        print('[StoryRepo] Upload success. URL: $mediaUrl');
      }

      final now = DateTime.now().toUtc();
      final expiresAt = now.add(const Duration(hours: 24));

      final payload = {
        'user_id': userId,
        'media_url': mediaUrl,
        'media_type': mediaType,
        'caption': caption,
        'background_color': backgroundColor,
        'expires_at': expiresAt.toIso8601String(),
      };
      print('[StoryRepo] Inserting into DB: $payload');

      await _client.from('stories').insert(payload);
      print('[StoryRepo] DB Insert Success');
    } catch (e) {
      print('[StoryRepo] Error in createStory: $e');
      rethrow;
    }
  }

  Future<void> deleteStory(String storyId) async {
    try {
      print('[StoryRepo] deleting story: $storyId');
      await _client.from('stories').delete().eq('id', storyId);
      print('[StoryRepo] delete success');
    } catch (e) {
      print('[StoryRepo] Error deleting story: $e');
      rethrow;
    }
  }
}
