// File: lib/features/stories/view_models/notifiers/story_notifier.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/supabase/supabase_client.dart';
import '../../models/story_model.dart';
import '../../repositories/story_repo.dart';

part 'story_notifier.g.dart';

@riverpod
class StoryNotifier extends _$StoryNotifier {
  late StoryRepo _repo;

  @override
  Future<List<List<StoryModel>>> build() async {
    _repo = StoryRepo(SupabaseDbAuthRepoClient.instance);
    return _fetchAndGroupStories();
  }

  Future<List<List<StoryModel>>> _fetchAndGroupStories() async {
    final stories = await _repo.fetchActiveStories();

    // Group by User ID
    final Map<String, List<StoryModel>> grouped = {};
    for (var story in stories) {
      if (!grouped.containsKey(story.userId)) {
        grouped[story.userId] = [];
      }
      grouped[story.userId]!.add(story);
    }

    // Convert to list of lists
    return grouped.values.toList();
  }

  Future<void> createStory({
    required String userId,
    required String mediaType,
    File? mediaFile,
    String? caption,
    String? backgroundColor,
  }) async {
    debugPrint('[StoryNotifier] createStory: UserId provided: $userId');

    try {
      await _repo.createStory(
        userId: userId,
        mediaType: mediaType,
        mediaFile: mediaFile,
        caption: caption,
        backgroundColor: backgroundColor,
      );
      debugPrint('[StoryNotifier] createStory: Success in Repo');
    } catch (e) {
      debugPrint('[StoryNotifier] createStory: Error in Repo: $e');
      rethrow;
    }

    // Refresh list
    ref.invalidateSelf();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchAndGroupStories());
  }

  Future<void> deleteStory(String storyId) async {
    try {
      await _repo.deleteStory(storyId);
      ref.invalidateSelf();
    } catch (e) {
      debugPrint('[StoryNotifier] Error deleting story: $e');
      rethrow;
    }
  }
}
