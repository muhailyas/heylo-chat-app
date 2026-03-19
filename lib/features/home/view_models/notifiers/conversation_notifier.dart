import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:heylo/core/session/session_store.dart';
import 'package:heylo/core/supabase/supabase_client.dart';
import 'package:heylo/core/utils/phone_utils.dart';
import 'package:heylo/features/auth/models/user_model.dart';
import 'package:heylo/features/auth/repositories/profile_repo.dart';
import 'package:heylo/features/chat/repositories/chat_repo.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'conversation_notifier.g.dart';

// View model for chat list item
class ChatConversationItem {
  final String peerId;
  final Map<String, dynamic> lastMessage;
  final UserModel? profile;
  final String? contactName;
  final int unreadCount;
  final bool isGroup;
  final Map<String, dynamic>? groupData;
  final bool isArchived;
  final bool isCommunity;

  const ChatConversationItem({
    required this.peerId,
    required this.lastMessage,
    this.profile,
    this.contactName,
    this.unreadCount = 0,
    this.isGroup = false,
    this.groupData,
    this.isArchived = false,
    this.isCommunity = false,
  });

  String get name => isGroup
      ? (groupData?['name'] ?? 'Group')
      : (contactName ?? profile?.phone ?? profile?.name ?? 'Unknown User');
  String get avatarUrl => isGroup
      ? (groupData?['avatar_url'] ?? '')
      : ((profile?.privacyProfilePhoto == 'everyone')
            ? (profile?.avatarUrl ?? '')
            : '');
  String get id => peerId;

  String get lastMessageContent {
    if (unreadCount > 1) {
      return '$unreadCount new messages';
    }

    final type = lastMessage['type'] as String? ?? 'text';
    final content = lastMessage['content'] as String? ?? '';
    final isViewOnce = lastMessage['is_view_once'] as bool? ?? false;

    // Check if vanish mode is active (last message is a toggle with non-'off' content)
    if (type == 'vanish_toggle' && content != 'off') {
      return '🔒 Disappearing messages enabled';
    }

    // If the last message is in vanish mode, show indicator
    if (isViewOnce && type != 'vanish_toggle') {
      return '🔒 Disappearing message';
    }

    switch (type) {
      case 'text':
        return content;
      case 'image':
        return '📷 Image';
      case 'voice':
        final durationMs = lastMessage['duration_ms'] as int? ?? 0;
        final d = Duration(milliseconds: durationMs);
        final m = d.inMinutes;
        final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
        return '🎵 Voice Message $m:$s';
      case 'file':
        return '📄 $content';
      case 'call':
        final parts = content.split('|');
        final base = parts[0];
        final status = parts.length > 1 ? parts[1] : 'completed';
        final durationMs = lastMessage['duration_ms'] as int? ?? 0;

        if (status == 'missed' || status == 'rejected') {
          return '📞 Missed $base';
        }

        if (durationMs > 0) {
          final d = Duration(milliseconds: durationMs);
          final m = d.inMinutes;
          final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
          return '📞 $base ($m:$s)';
        }
        return '📞 $base';
      case 'revoked':
        return '🚫 Message deleted';
      case 'vanish_toggle':
        return content == 'off'
            ? 'Disappearing messages turned off'
            : '🔒 Disappearing messages enabled';
      default:
        return content.isNotEmpty ? content : '[$type]';
    }
  }

  DateTime get timestamp => DateTime.parse(lastMessage['created_at']).toLocal();
}

class ConversationListState {
  final List<ChatConversationItem> items;
  final bool isPaginating;
  final bool hasMore;

  const ConversationListState({
    this.items = const [],
    this.isPaginating = false,
    this.hasMore = true,
  });

  ConversationListState copyWith({
    List<ChatConversationItem>? items,
    bool? isPaginating,
    bool? hasMore,
  }) {
    return ConversationListState(
      items: items ?? this.items,
      isPaginating: isPaginating ?? this.isPaginating,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

@riverpod
class ConversationNotifier extends _$ConversationNotifier {
  SupabaseProfileRepo get _profileRepo =>
      SupabaseProfileRepo(SupabaseDbAuthRepoClient.instance);

  ChatRepo get _chatRepo => ChatRepo(Supabase.instance.client);

  RealtimeChannel? _realtimeChannel;
  final AudioPlayer _soundPlayer = AudioPlayer();
  String? _myId;

  @override
  Future<ConversationListState> build() async {
    _myId = await SessionStore.readUid();

    // Listen to Realtime for new messages to update list
    if (_myId != null) {
      final channelName = 'public:conversations:$_myId';
      _realtimeChannel = Supabase.instance.client
          .channel(channelName)
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'messages',
            callback: (payload) {
              if (payload.eventType == PostgresChangeEvent.insert) {
                final newMsg = payload.newRecord;
                if (newMsg['sender_id'] != _myId) {
                  _chatRepo.markDelivered(newMsg['id']);
                  _playReceiveSound();
                }
              }
              _refreshSingle(
                payload.newRecord.isNotEmpty
                    ? payload.newRecord
                    : payload.oldRecord,
                payload.eventType,
              );
            },
          )
          .subscribe((status, [error]) {
            debugPrint(
              '[ConversationNotifier] Realtime Status ($channelName): $status',
            );
          });

      // Listen to groups table for metadata updates
      Supabase.instance.client
          .channel('public:groups:$_myId')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'groups',
            callback: (payload) {
              _refreshGroup(payload.newRecord);
            },
          )
          .subscribe();
    }

    ref.onDispose(() {
      _realtimeChannel?.unsubscribe();
      _soundPlayer.dispose();
    });

    return _fetchAndHydrate();
  }

  Future<void> _playReceiveSound() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool('pref_conversation_tones') ?? true;
      if (!enabled) return;

      // Ensure the asset path is correct
      await _soundPlayer.setAsset('assets/sounds/receive_message_v2.mp3');
      await _soundPlayer.play();
    } catch (e) {
      debugPrint('[ConversationNotifier] Error playing sound: $e');
    }
  }

  Future<ConversationListState> _fetchAndHydrate() async {
    if (_myId == null) {
      return const ConversationListState(items: [], hasMore: false);
    }

    try {
      final rawConvs = await _chatRepo.getConversations(_myId!);

      // Mark all incoming messages in the conversation list as delivered
      for (var msg in rawConvs) {
        if (msg['sender_id'] != _myId && msg['status'] == 'sent') {
          _chatRepo.markDelivered(msg['id']);
        }
      }

      final items = await _hydrate(rawConvs);

      return ConversationListState(
        items: items,
        hasMore: false, // pagination not implemented for MVP
        isPaginating: false,
      );
    } catch (e) {
      print('[ConversationNotifier] Fetch error: $e');
      // Return empty state but allow notification of error if needed
      return const ConversationListState(items: [], hasMore: false);
    }
  }

  Future<Map<String, String>> _fetchLocalContactNames() async {
    if (!await Permission.contacts.isGranted) return {};
    try {
      final contacts = await FlutterContacts.getContacts(
        withProperties: true,
        withPhoto: false,
      );
      final map = <String, String>{};
      for (var c in contacts) {
        for (var p in c.phones) {
          final norm = PhoneUtils.normalize(p.number);
          if (norm != null) map[norm] = c.displayName;
        }
      }
      return map;
    } catch (e) {
      print('[ConversationNotifier] Failed to fetch contacts: $e');
      return {};
    }
  }

  Future<List<ChatConversationItem>> _hydrate(
    List<Map<String, dynamic>> rawMessages,
  ) async {
    if (rawMessages.isEmpty) return [];

    // Extract peer IDs and Group IDs
    final uids = <String>{};
    final gids = <String>{};
    final groupMap = <String, Map<String, dynamic>>{};

    for (var msg in rawMessages) {
      final gid = msg['group_id'] as String?;
      if (gid != null) {
        if (msg.containsKey('group_info') && msg['group_info'] != null) {
          groupMap[gid] = msg['group_info'] as Map<String, dynamic>;
        } else {
          gids.add(gid);
        }
      } else {
        final sender = msg['sender_id'];
        final receiver = msg['receiver_id'];
        final peer = sender == _myId ? receiver : sender;
        if (peer != null) uids.add(peer);
      }
    }

    // Fetch profiles
    final profiles = await _profileRepo.fetchUsers(uids.toList());
    final profileMap = {for (var p in profiles) p.uid: p};

    // Fetch remaining groups (if any not cached)
    if (gids.isNotEmpty) {
      try {
        final res = await Supabase.instance.client
            .from('groups')
            .select()
            .filter('id', 'in', gids.toList());
        for (var g in (res as List)) {
          groupMap[g['id']] = g as Map<String, dynamic>;
        }
      } catch (e) {
        debugPrint('[ConversationNotifier] Error fetching groups: $e');
      }
    }

    // Fetch local contacts
    final contactMap = await _fetchLocalContactNames();

    // Fetch archived status
    final prefs = await SharedPreferences.getInstance();

    return rawMessages
        .map((msg) {
          final gid = msg['group_id'] as String?;
          final peerId =
              gid ??
              (msg['sender_id'] == _myId
                  ? msg['receiver_id']
                  : msg['sender_id']);
          if (peerId == null) {
            return null;
          }

          final isGroupPeer = gid != null;
          final clearedKey = isGroupPeer
              ? 'cleared_at_group:$peerId'
              : 'cleared_at_$peerId';
          final clearedAtStr = prefs.getString(clearedKey);

          if (clearedAtStr != null) {
            final clearedAt = DateTime.parse(clearedAtStr);
            final createdAt = DateTime.parse(msg['created_at']);
            if (createdAt.difference(clearedAt).inSeconds <= 0) {
              // Safety margin
              return null;
            }
          }

          final isArchived = prefs.getBool('archive_$peerId') ?? false;

          if (gid != null) {
            return ChatConversationItem(
              peerId: gid,
              lastMessage: msg,
              isGroup: true,
              groupData: groupMap[gid],
              isArchived: isArchived,
              isCommunity: groupMap[gid]?['is_community'] ?? false,
            );
          }

          final profile = profileMap[peerId];
          String? contactName;
          if (profile != null) {
            final normalizedPhone = PhoneUtils.normalize(profile.phone);
            if (normalizedPhone != null) {
              contactName = contactMap[normalizedPhone];
            }
          }

          return ChatConversationItem(
            peerId: peerId,
            lastMessage: msg,
            profile: profile,
            contactName: contactName,
            isArchived: isArchived,
          );
        })
        .whereType<ChatConversationItem>()
        .toList();
  }

  Future<void> _refreshSingle(
    Map<String, dynamic> newMsg,
    PostgresChangeEvent event,
  ) async {
    // Optimistic up-to-top
    final current = state.value;
    if (current == null) return;

    final sender = newMsg['sender_id'];
    final receiver = newMsg['receiver_id'];
    final gid = newMsg['group_id'] as String?;
    final peerId = gid ?? (sender == _myId ? receiver : sender);

    if (peerId == null) return;

    // Need to re-hydrate this single one
    final existingIndex = current.items.indexWhere((i) => i.peerId == peerId);

    ChatConversationItem newItem;

    final isRead = newMsg['is_read'] as bool? ?? false;

    if (existingIndex != -1) {
      final existing = current.items[existingIndex];

      int newUnread = existing.unreadCount;
      if (gid != null) {
        // Increment only on INSERT for groups
        if (event == PostgresChangeEvent.insert && sender != _myId) {
          newUnread++;
        }
      } else {
        if (isRead) {
          newUnread = 0;
        } else if (event == PostgresChangeEvent.insert && sender != _myId) {
          // Increment only on INSERT for DMs
          newUnread++;
        }
      }

      newItem = ChatConversationItem(
        peerId: existing.peerId,
        lastMessage: newMsg,
        profile: existing.profile,
        contactName: existing.contactName,
        unreadCount: newUnread,
        isGroup: existing.isGroup,
        groupData: existing.groupData,
      );

      final newItems = List<ChatConversationItem>.from(current.items);
      newItems.removeAt(existingIndex);
      newItems.insert(0, newItem);
      state = AsyncValue.data(current.copyWith(items: newItems));
    } else {
      // New conversation
      final list = await _hydrate([newMsg]);
      if (list.isNotEmpty) {
        state = AsyncValue.data(
          current.copyWith(items: [list.first, ...current.items]),
        );
      }
    }
  }

  Future<void> _refreshGroup(Map<String, dynamic> newGroup) async {
    final current = state.value;
    if (current == null) return;

    final gid = newGroup['id'] as String;
    final existingIndex = current.items.indexWhere((i) => i.peerId == gid);

    if (existingIndex != -1) {
      final existing = current.items[existingIndex];
      final newItem = ChatConversationItem(
        peerId: existing.peerId,
        lastMessage: existing.lastMessage,
        profile: existing.profile,
        contactName: existing.contactName,
        unreadCount: existing.unreadCount,
        isGroup: true,
        groupData: newGroup,
      );

      final newItems = List<ChatConversationItem>.from(current.items);
      newItems[existingIndex] = newItem;
      state = AsyncValue.data(current.copyWith(items: newItems));
    }
  }

  Future<void> loadMore() async {
    // Pagination not supported in MVP
  }

  Future<void> deleteConversation(String peerId, bool isGroup) async {
    final myId = _myId;
    if (myId == null) return;

    // Optimistic remove
    final current = state.value;
    if (current != null) {
      final newItems = current.items.where((i) => i.peerId != peerId).toList();
      state = AsyncValue.data(current.copyWith(items: newItems));
    }

    // Local Soft Delete / Hide
    // We use the same 'cleared_at' mechanic or a 'deleted_conversations' list
    final prefs = await SharedPreferences.getInstance();

    // 1. Mark as hidden/deleted in prefs
    // We can use a simplified 'deleted_chat_ID' bool
    await prefs.setBool('deleted_conversation_$peerId', true);

    // 2. Also update 'cleared_at' to now, so if they reopen it, it's empty
    await prefs.setString(
      'cleared_at_group:$peerId',
      DateTime.now().toUtc().toIso8601String(),
    );
    if (!isGroup) {
      await prefs.setString(
        'cleared_at_$peerId',
        DateTime.now().toUtc().toIso8601String(),
      );
    }
  }

  Future<void> archiveConversation(String peerId) async {
    // Local archive logic using SharedPreferences for MVP
    final prefs = await SharedPreferences.getInstance();
    // Toggle? Or Set? User asked to see archived tabs. Usually "Archive" means TRUE.
    // Check if already archived?
    // Let's assume this is "Set Archive = true" action.
    await prefs.setBool('archive_$peerId', true);

    final current = state.value;
    if (current != null) {
      final newItems = current.items.map((i) {
        if (i.peerId == peerId) {
          return ChatConversationItem(
            peerId: i.peerId,
            lastMessage: i.lastMessage,
            profile: i.profile,
            contactName: i.contactName,
            unreadCount: i.unreadCount,
            isGroup: i.isGroup,
            groupData: i.groupData,
            isArchived: true,
          );
        }
        return i;
      }).toList();
      state = AsyncValue.data(current.copyWith(items: newItems));
    }
  }

  Future<void> unarchiveConversation(String peerId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('archive_$peerId');

    final current = state.value;
    if (current != null) {
      final newItems = current.items.map((i) {
        if (i.peerId == peerId) {
          return ChatConversationItem(
            peerId: i.peerId,
            lastMessage: i.lastMessage,
            profile: i.profile,
            contactName: i.contactName,
            unreadCount: i.unreadCount,
            isGroup: i.isGroup,
            groupData: i.groupData,
            isArchived: false,
          );
        }
        return i;
      }).toList();
      state = AsyncValue.data(current.copyWith(items: newItems));
    }
  }
}
