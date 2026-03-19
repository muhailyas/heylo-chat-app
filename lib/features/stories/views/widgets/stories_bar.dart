// File: lib/features/stories/views/widgets/stories_bar.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heylo/core/widgets/avatar_image.dart';
import 'package:heylo/features/auth/view_model/notifiers/auth_notifier.dart';

import '../../../home/views/widgets/chat_list_shimmer.dart';
import '../../models/story_model.dart';
import '../../view_models/notifiers/story_notifier.dart';
import '../create_story_screen.dart';
import '../story_view_screen.dart';
import '../widgets/story_circle.dart';

class StoriesBar extends ConsumerWidget {
  const StoriesBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storiesAsync = ref.watch(storyProvider);
    final myUid = ref.watch(authProvider).userId;

    return Container(
      height: 110,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
      ),
      child: storiesAsync.when(
        data: (groupedStories) {
          // 1. Separate "My Stories" from "Others"
          final myStoriesList = groupedStories
              .where((list) => list.isNotEmpty && list.first.userId == myUid)
              .toList();

          final myStories = myStoriesList.isNotEmpty
              ? myStoriesList.first
              : <StoryModel>[];

          final otherStories = groupedStories
              .where((list) => list.isNotEmpty && list.first.userId != myUid)
              .toList();

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: 1 + otherStories.length, // 1 for "Me" + others
            itemBuilder: (context, index) {
              if (index == 0) {
                // "My Status" Item
                return Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: StoryCircle(
                    stories: myStories,
                    isMe: true,
                    onTap: () {
                      if (myStories.isEmpty) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CreateStoryScreen(),
                          ),
                        );
                      } else {
                        _showMyStoryOptions(context, myStories);
                      }
                    },
                  ),
                );
              }

              // Other User's Story
              final stories = otherStories[index - 1];
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: StoryCircle(
                  stories: stories,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StoryViewScreen(stories: stories),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
        loading: () => const StoryShimmerRow(),
        error: (err, stack) {
          debugPrint('[StoriesBar] Error: $err\n$stack');
          // Still show the "Me" button even on error
          return ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              StoryCircle(
                stories: const [],
                isMe: true,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateStoryScreen(),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _showMyStoryOptions(BuildContext context, List<StoryModel> myStories) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              const SizedBox(height: 20),
              _buildModernOption(
                context,
                icon: Icons.play_arrow_rounded,
                title: 'View My Status',
                subtitle: '${myStories.length} updates shared',
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StoryViewScreen(stories: myStories),
                    ),
                  );
                },
              ),
              _buildModernOption(
                context,
                icon: Icons.add_rounded,
                title: 'Add New Status',
                subtitle: 'Share a photo or text update',
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateStoryScreen(),
                    ),
                  );
                },
              ),
              _buildModernOption(
                context,
                icon: Icons.edit_note_rounded,
                title: 'Manage Updates',
                subtitle: 'View and delete your updates',
                onTap: () {
                  Navigator.pop(context);
                  _showMyStoriesManager(context, myStories);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _showMyStoriesManager(BuildContext context, List<StoryModel> myStories) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(24.0),
                child: Text(
                  'Manage Status',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: myStories.length,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemBuilder: (context, index) {
                    final story = myStories[index];
                    return Consumer(
                      builder: (context, ref, _) => ListTile(
                        leading: AvatarImage(
                          url: story.mediaUrl,
                          radius: 24,
                          fallbackName: story.mediaType == 'text' ? 'T' : 'I',
                        ),
                        title: Text(
                          story.caption ??
                              (story.mediaType == 'text'
                                  ? 'Text status'
                                  : 'Image status'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${story.createdAt.hour}:${story.createdAt.minute.toString().padLeft(2, '0')}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.red,
                          ),
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete Status?'),
                                content: const Text(
                                  'This will permanently remove this update.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text(
                                      'Delete',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              await ref
                                  .read(storyProvider.notifier)
                                  .deleteStory(story.id);
                              if (context.mounted) Navigator.pop(context);
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernOption(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDanger = false,
  }) {
    final theme = Theme.of(context);
    final color = isDanger ? Colors.red : theme.primaryColor;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: isDanger ? Colors.red : null,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface.withOpacity(0.5),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurface.withOpacity(0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
