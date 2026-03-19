import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heylo/features/auth/view_model/notifiers/auth_notifier.dart';
import 'package:heylo/features/chat/view_models/notifiers/global_typing_notifier.dart';
import 'package:heylo/features/chat/view_models/notifiers/user_presence_notifier.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/providers/contact_provider.dart';
import '../../../../core/router/route_generator.dart';
import '../../../stories/views/widgets/stories_bar.dart';
import '../../view_models/notifiers/conversation_notifier.dart';
import '../../view_models/states/chat_search_query_provider.dart';
import '../../view_models/states/message_search_provider.dart';
import '../widgets/chat_list_shimmer.dart';
import '../widgets/chat_tile.dart';
import '../widgets/empty_state_widget.dart';

class ChatsTab extends ConsumerWidget {
  const ChatsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversationAsync = ref.watch(conversationProvider);
    final searchQuery = ref.watch(chatSearchQueryProvider).toLowerCase();

    // Get current user ID robustly via authProvider
    final authState = ref.watch(authProvider);
    final currentUserId =
        authState.userId ?? Supabase.instance.client.auth.currentUser?.id;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0),
      child: conversationAsync.when(
        data: (state) {
          final allConversations = state.items;
          final archivedCount = allConversations
              .where((c) => c.isArchived)
              .length;
          final activeConversations = allConversations
              .where(
                (c) =>
                    c.name.toLowerCase().contains(searchQuery) && !c.isArchived,
              )
              .toList();

          return RefreshIndicator(
            onRefresh: () async {
              // ignore: unused_result
              await ref.refresh(conversationProvider.future);
              if (searchQuery.isNotEmpty) {
                // ignore: unused_result
                await ref.refresh(messageSearchProvider.future);
              }
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                const SliverToBoxAdapter(child: StoriesBar()),
                if (activeConversations.isNotEmpty) ...[
                  if (searchQuery.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 16,
                        ),
                        child: Text(
                          "Contacts",
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ),

                  // Archived Tile (only if search is empty and has archived)
                  if (searchQuery.isEmpty && archivedCount > 0)
                    SliverToBoxAdapter(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 4,
                        ),
                        leading: const Icon(
                          Icons.archive_outlined,
                          color: Colors.grey,
                        ),
                        title: const Text(
                          'Archived',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: Text(
                          '$archivedCount',
                          style: const TextStyle(color: Colors.grey),
                        ),
                        onTap: () {
                          Navigator.pushNamed(
                            context,
                            RouteGenerator.archivedChats,
                          );
                        },
                      ),
                    ),

                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, i) {
                      final item = activeConversations[i];
                      // Presence
                      final presenceState = ref.watch(userPresenceProvider);
                      final isOnline =
                          !item.isGroup &&
                          (presenceState[item.peerId] ?? false);
                      // Typing
                      final typingState = ref.watch(globalTypingProvider);
                      final typingUsers = typingState[item.peerId] ?? [];

                      return Consumer(
                        builder: (context, ref, child) {
                          final savedName =
                              (!item.isGroup && item.profile?.phone != null)
                              ? ref.watch(
                                  contactNameProvider(item.profile!.phone),
                                )
                              : null;
                          final String displayName = item.isGroup
                              ? item.name
                              : (savedName ??
                                    (item.name.isNotEmpty
                                        ? item.name
                                        : item.peerId));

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
                              isOnline: isOnline,
                              isGroup: item.isGroup,
                              heroTag: 'chat_${item.peerId}',
                              onLongPress: () =>
                                  _showConversationOptions(context, item, ref),
                              onTap: () {
                                final heroTag = 'chat_${item.peerId}';
                                final route = item.peerId == 'heylo_ai'
                                    ? RouteGenerator.aiChatRoom
                                    : RouteGenerator.chatRoom;
                                Navigator.pushNamed(
                                  context,
                                  route,
                                  arguments: ChatRoomArgs(
                                    name: displayName,
                                    peerId: item.peerId,
                                    avatarUrl: item.avatarUrl,
                                    phone: item.profile?.phone ?? '',
                                    isGroup: item.isGroup,
                                    groupId: item.isGroup ? item.peerId : null,
                                    isCommunity: item.isCommunity,
                                    heroTag: heroTag,
                                  ),
                                );
                              },
                              typingUsers: typingUsers,
                              searchQuery: searchQuery,
                            ),
                          );
                        },
                      );
                    }, childCount: activeConversations.length),
                  ),
                ],

                // Message Search Results
                if (searchQuery.isNotEmpty) ...[
                  Consumer(
                    builder: (context, ref, _) {
                      final messageSearch = ref.watch(messageSearchProvider);
                      return messageSearch.when(
                        data: (messages) {
                          if (messages.isEmpty) {
                            if (activeConversations.isEmpty) {
                              return SliverFillRemaining(
                                hasScrollBody: false,
                                child: Center(
                                  child: Text(
                                    'No results found for "$searchQuery"',
                                    style: Theme.of(context).textTheme.bodyLarge
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withOpacity(0.6),
                                        ),
                                  ),
                                ),
                              );
                            }
                            return const SliverToBoxAdapter(
                              child: SizedBox.shrink(),
                            );
                          }

                          return SliverMainAxisGroup(
                            slivers: [
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    16,
                                    16,
                                    8,
                                  ),
                                  child: Text(
                                    "Messages",
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ),
                              ),
                              SliverList(
                                delegate: SliverChildBuilderDelegate((
                                  context,
                                  i,
                                ) {
                                  final msg = messages[i];
                                  final content = msg['content'] as String;
                                  final createdAt = DateTime.parse(
                                    msg['created_at'],
                                  );

                                  final sender =
                                      msg['sender'] as Map<String, dynamic>? ??
                                      {};
                                  final receiver =
                                      msg['receiver']
                                          as Map<String, dynamic>? ??
                                      {};

                                  final senderName = sender['name'] as String?;
                                  final senderPhone =
                                      sender['phone'] as String?;
                                  final senderAvatar =
                                      sender['avatar_url'] as String?;

                                  final receiverName =
                                      receiver['name'] as String?;
                                  final receiverPhone =
                                      receiver['phone'] as String?;
                                  final receiverAvatar =
                                      receiver['avatar_url'] as String?;

                                  final groupInfo =
                                      msg['groups'] as Map<String, dynamic>?;
                                  final groupName =
                                      groupInfo?['name'] as String?;
                                  final isGroupMsg = groupName != null;

                                  // Identify "Me" accurately
                                  final myId = currentUserId;
                                  final msgSenderId = msg['sender_id']
                                      ?.toString();
                                  final msgReceiverId = msg['receiver_id']
                                      ?.toString();

                                  // Boolean check: Did I send this?
                                  final isMe = (msgSenderId == myId);

                                  // DISPLAY LOGIC
                                  String displayName;
                                  String messagePrefix = '';

                                  if (isGroupMsg) {
                                    displayName = groupName;
                                    final sName =
                                        (senderName != null &&
                                            senderName.isNotEmpty)
                                        ? senderName
                                        : (senderPhone ?? 'Unknown');
                                    messagePrefix = isMe ? 'You: ' : '$sName: ';
                                  } else {
                                    // 1:1 Chat
                                    if (isMe) {
                                      displayName =
                                          (receiverName != null &&
                                              receiverName.isNotEmpty)
                                          ? receiverName
                                          : (receiverPhone ??
                                                msgReceiverId ??
                                                'Chat');
                                      messagePrefix = 'You: ';
                                    } else {
                                      displayName =
                                          (senderName != null &&
                                              senderName.isNotEmpty)
                                          ? senderName
                                          : (senderPhone ??
                                                msgSenderId ??
                                                'Unknown');
                                      messagePrefix = '';
                                    }
                                  }
                                  final targetPeerId = isGroupMsg
                                      ? (msg['group_id'] ?? '')
                                      : (isMe
                                            ? (msgReceiverId ?? '')
                                            : (msgSenderId ?? ''));

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: ChatTile(
                                      name: displayName,
                                      peerId: targetPeerId,
                                      message: '$messagePrefix$content',
                                      time:
                                          "${createdAt.hour}:${createdAt.minute.toString().padLeft(2, '0')}",
                                      unread: 0,
                                      muted: false,
                                      onTap: () {
                                        // NAVIGATION LOGIC
                                        final targetNameForNav = displayName;
                                        String targetPeerId;
                                        String targetAvatar;
                                        bool isGroup = isGroupMsg;

                                        if (isGroup) {
                                          targetPeerId = msg['group_id'] ?? '';
                                          targetAvatar = '';
                                        } else {
                                          targetPeerId = isMe
                                              ? (msgReceiverId ?? '')
                                              : (msgSenderId ?? '');
                                          targetAvatar = isMe
                                              ? (receiverAvatar ?? '')
                                              : (senderAvatar ?? '');
                                        }

                                        if (targetPeerId == 'heylo_ai') {
                                          Navigator.pushNamed(
                                            context,
                                            RouteGenerator.aiChatRoom,
                                            arguments: ChatRoomArgs(
                                              name: 'Heylo AI',
                                              peerId: 'heylo_ai',
                                              avatarUrl: '', // Local asset used
                                              phone: '',
                                              isGroup: false,
                                              heroTag: 'avatar_heylo_ai',
                                            ),
                                          );
                                          return;
                                        }

                                        Navigator.pushNamed(
                                          context,
                                          RouteGenerator.chatRoom,
                                          arguments: ChatRoomArgs(
                                            name: targetNameForNav,
                                            peerId: targetPeerId,
                                            avatarUrl: targetAvatar,
                                            phone: isGroup
                                                ? ''
                                                : (isMe
                                                      ? (receiverPhone ?? '')
                                                      : (senderPhone ?? '')),
                                            isGroup: isGroup,
                                            groupId: isGroup
                                                ? targetPeerId
                                                : null,
                                            highlightMessageId: msg['id'],
                                            heroTag: 'msg_${msg['id']}',
                                          ),
                                        );
                                      },
                                      avatarUrl: isMe
                                          ? receiverAvatar
                                          : senderAvatar,
                                      searchQuery: searchQuery,
                                    ),
                                  );
                                }, childCount: messages.length),
                              ),
                            ],
                          );
                        },
                        loading: () => const SliverToBoxAdapter(
                          child: ChatListShimmer(showStories: false),
                        ),
                        error: (err, _) => SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Error searching messages: $err',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],

                if (activeConversations.isEmpty && searchQuery.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyStateWidget(
                      title: "It's quiet here...",
                      subtitle:
                          "Start a new conversation to connect with your friends instantly.",
                      icon: Icons.chat_bubble_outline_rounded,
                      actionLabel: "Start Messaging",
                      onAction: () => Navigator.pushNamed(
                        context,
                        RouteGenerator.newChatContact,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
        loading: () => const SingleChildScrollView(child: ChatListShimmer()),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text("Error loading chats: $err"),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.refresh(conversationProvider),
                child: const Text("Retry"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showConversationOptions(
    BuildContext context,
    ChatConversationItem item,
    WidgetRef ref,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Icon(
                Icons.archive_outlined,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              title: Text(
                'Archive',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                ref
                    .read(conversationProvider.notifier)
                    .archiveConversation(item.peerId);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Conversation archived')),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: Colors.redAccent,
              ),
              title: const Text(
                'Delete',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(context, item, ref);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(
    BuildContext context,
    ChatConversationItem item,
    WidgetRef ref,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        title: const Text('Delete Conversation?'),
        content: const Text(
          'This will clear the chat history from your device. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref
                  .read(conversationProvider.notifier)
                  .deleteConversation(item.peerId, item.isGroup);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Conversation deleted')),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
