import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heylo/core/router/route_generator.dart';
import 'package:heylo/features/home/view_models/notifiers/conversation_notifier.dart';
import 'package:heylo/features/home/views/widgets/chat_tile.dart';

class ArchivedChatsScreen extends ConsumerWidget {
  const ArchivedChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversationAsync = ref.watch(conversationProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Archived')),
      body: conversationAsync.when(
        data: (state) {
          final archived = state.items.where((c) => c.isArchived).toList();

          if (archived.isEmpty) {
            return Center(
              child: Text(
                'No archived chats',
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: Colors.grey),
              ),
            );
          }

          return ListView.builder(
            itemCount: archived.length,
            padding: const EdgeInsets.all(16),
            itemBuilder: (context, index) {
              final item = archived[index];
              final displayName = item.name.isNotEmpty
                  ? item.name
                  : item.peerId;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ChatTile(
                  name: displayName,
                  message: item.lastMessageContent,
                  time:
                      "${item.timestamp.hour}:${item.timestamp.minute.toString().padLeft(2, '0')}",
                  avatarUrl: item.avatarUrl,
                  unread: item.unreadCount,
                  peerId: item.peerId,
                  muted: false,
                  onTap: () {
                    // Navigate to chat
                    Navigator.pushNamed(
                      context,
                      RouteGenerator.chatRoom,
                      arguments: ChatRoomArgs(
                        name: displayName,
                        peerId: item.peerId,
                        avatarUrl: item.avatarUrl,
                        phone: item.profile?.phone ?? '',
                        isGroup: item.isGroup,
                        groupId: item.isGroup ? item.peerId : null,
                        heroTag: 'archived_chat_${item.peerId}',
                      ),
                    );
                  },
                  onLongPress: () {
                    // Option to Unarchive
                    _showUnarchiveOption(context, item, ref);
                  },
                  isOnline: false,
                  typingUsers: const [],
                  isGroup: item.isGroup,
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text('Error: $e')),
      ),
    );
  }

  void _showUnarchiveOption(
    BuildContext context,
    ChatConversationItem item,
    WidgetRef ref,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.unarchive_outlined),
          title: const Text('Unarchive'),
          onTap: () {
            Navigator.pop(ctx);
            ref
                .read(conversationProvider.notifier)
                .unarchiveConversation(item.peerId);
          },
        ),
      ),
    );
  }
}
