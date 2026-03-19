import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heylo/features/ai_chat/view_models/ai_chat_notifier.dart';
import 'package:heylo/features/chat/views/message_info_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shimmer/shimmer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/voice_player_service.dart';
import '../../../core/widgets/system_ui_handler.dart';
import '../../auth/view_model/notifiers/auth_notifier.dart';
import '../../chat/models/chat_message.dart';
import '../../chat/views/media_preview_screen.dart';

class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({
    super.key,
    required this.name,
    required this.peerId,
    required this.avatarUrl,
    required this.phone,
    this.isGroup = false,
    this.groupId,
    this.highlightMessageId,
    this.heroTag,
  });

  final String name;
  final String peerId;
  final String avatarUrl;
  final String phone;
  final bool isGroup;
  final String? groupId;
  final String? highlightMessageId;
  final String? heroTag;

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  bool _hasText = false;
  final Map<String, GlobalKey> _messageKeys = {};
  bool _showScrollToBottom = false;
  String? _highlightedMessageId;
  List<String> _searchResults = [];
  int _currentMatchIndex = 0;

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
      _searchResults.clear();
      _currentMatchIndex = 0;
    });

    if (query.isEmpty) return;

    final messages = ref.read(aiChatProvider(widget.peerId)).messages;
    final matches = messages
        .where(
          (m) =>
              !m.isRevoked &&
              m.type == ChatMessageType.text &&
              m.content.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();

    if (matches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No result found'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    setState(() {
      _searchResults = matches.map((m) => m.id).toList();
      // Start with the most recent (effectively the first found in standard iteration if list is desc?
      // Actually messages are simplified desc usually.
      // Let's assume list order.
      _currentMatchIndex = 0;
    });

    _scrollToMessage(_searchResults[_currentMatchIndex]);
  }

  void _nextMatch() {
    if (_searchResults.isEmpty) return;
    setState(() {
      if (_currentMatchIndex < _searchResults.length - 1) {
        _currentMatchIndex++;
      } else {
        _currentMatchIndex = 0; // Wrap around
      }
    });
    _scrollToMessage(_searchResults[_currentMatchIndex]);
  }

  void _prevMatch() {
    if (_searchResults.isEmpty) return;
    setState(() {
      if (_currentMatchIndex > 0) {
        _currentMatchIndex--;
      } else {
        _currentMatchIndex = _searchResults.length - 1; // Wrap around
      }
    });
    _scrollToMessage(_searchResults[_currentMatchIndex]);
  }

  void _clearSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchQuery = '';
        _searchController.clear();
        _searchResults.clear();
        _currentMatchIndex = 0;
      }
    });
  }

  String get _roomId =>
      widget.isGroup ? 'group:${widget.peerId}' : widget.peerId;

  Future<void> _scrollToMessage(String id) async {
    // 0. Wait for initial load to complete (otherwise loadUntilMessageFound will fail due to pagination lock)
    int waitCycles = 0;
    while (ref.read(aiChatProvider(widget.peerId)).isPaginating &&
        waitCycles < 50) {
      await Future.delayed(const Duration(milliseconds: 100));
      waitCycles++;
    }

    // 1. Check if message is already loaded
    // Read state directly
    final currentMessages = ref.read(aiChatProvider(widget.peerId)).messages;

    // Attempt to find message in current state
    bool found = currentMessages.any((m) => m.id == id);
    if (!found) {
      // Load history until found
      debugPrint('[ChatRoom] Message $id not loaded, searching history...');
      found = await ref
          .read(aiChatProvider(widget.peerId).notifier)
          .loadUntilMessageFound(id);
    }

    if (!found) {
      debugPrint('[ChatRoom] Target message $id could not be found.');
      return;
    }

    // 2. Wait for UI to rebuild with new messages
    await Future.delayed(const Duration(milliseconds: 300));

    // 3. Try to find the RenderObject via GlobalKey
    GlobalKey? key = _messageKeys[id];
    if (key?.currentContext == null) {
      // 4. If key is null, it means it's off-screen.
      // Re-read messages to get index accounting for Date Separators
      final messages = ref.read(aiChatProvider(widget.peerId)).messages;

      final List<dynamic> uiItems = [];
      final typingUsers = ref.read(aiChatProvider(widget.peerId)).typingUsers;
      final typingCount = typingUsers.length;

      // Add typing bubbles at the start of the reversed list
      for (int i = 0; i < typingCount; i++) {
        uiItems.add('typing');
      }

      for (int i = 0; i < messages.length; i++) {
        final m = messages[i];
        uiItems.add(m);

        final next = i + 1 < messages.length ? messages[i + 1] : null;
        if (next == null || !DateUtils.isSameDay(m.timestamp, next.timestamp)) {
          uiItems.add(m.timestamp);
        }
      }

      final rawIndex = uiItems.indexWhere(
        (item) => item is ChatMessage && item.id == id,
      );

      if (rawIndex != -1) {
        if (rawIndex > 15 && _scroll.hasClients) {
          debugPrint(
            '[ChatRoom] Deep link detected (index $rawIndex). Jumping to max extent.',
          );
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        } else {
          // For recent messages, a rough jump is fine avoiding large jumps
          final roughOffset = rawIndex * 100.0;
          if (_scroll.hasClients) {
            _scroll.jumpTo(
              roughOffset.clamp(0.0, _scroll.position.maxScrollExtent),
            );
          }
        }

        // Wait for frame build / image layout
        await Future.delayed(const Duration(milliseconds: 600));
        key = _messageKeys[id];
      }
    }

    // 5. Final attempt to Ensure Visible
    if (key?.currentContext != null) {
      debugPrint(
        '[ChatRoom] Scroll target context found. Ensuring visible message $id.',
      );

      // Use PostFrameCallback to avoid semantics/layout assertion errors
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || key?.currentContext == null) return;

        Scrollable.ensureVisible(
          key!.currentContext!,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          alignment: 0.5,
        );

        setState(() => _highlightedMessageId = id);
        Future.delayed(const Duration(milliseconds: 2500), () {
          if (mounted && _highlightedMessageId == id) {
            setState(() => _highlightedMessageId = null);
          }
        });
      });
    } else {
      debugPrint(
        '[ChatRoom] Still cannot find context for message $id after scrolling.',
      );
    }
  }

  DateTime? _lastSeen;
  String? _avatarUrl;
  bool _canShowPresence = true;
  int _newMessagesCount = 0;
  bool _canShowReadReceipts = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  StreamSubscription? _peerSub;
  final Set<String> _animatedMessages = {};

  @override
  void initState() {
    super.initState();

    // Clear unread count - TODO: Implement for Supabase messages
    // ZegoZimService.instance.clearConversationUnreadMessageCount ...
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      ref.read(aiChatProvider(widget.peerId).notifier).clearUnread();
    });
    // Reset voice positions & playback when entering the room
    Future.microtask(() {
      if (mounted) {
        ref.read(voicePlayerServiceProvider.notifier).reset();
        ref
            .read(aiChatProvider(widget.peerId).notifier)
            .setPeerName(widget.name);
        _avatarUrl = widget.avatarUrl;
        _fetchPeerInfo();

        if (widget.highlightMessageId != null) {
          debugPrint('Highlighting message: ${widget.highlightMessageId}');
          _scrollToMessage(widget.highlightMessageId!);
        }
      }
    });

    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _peerSub?.cancel();
    _scroll.dispose();
    _input.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchPeerInfo() async {
    if (widget.isGroup) return;

    // Initial fetch
    await _updatePeerInfo();

    // Listen for real-time updates to peer's status/privacy
    _peerSub = Supabase.instance.client
        .from('users')
        .stream(primaryKey: ['uid'])
        .eq('uid', widget.peerId)
        .listen((data) {
          if (data.isNotEmpty) {
            _parsePeerInfo(data.first);
          }
        });
  }

  Future<void> _updatePeerInfo() async {
    try {
      final res = await Supabase.instance.client
          .from('users')
          .select()
          .eq('uid', widget.peerId)
          .maybeSingle();
      if (res != null) _parsePeerInfo(res);
    } catch (e) {
      debugPrint('[ChatRoom] Failed to fetch peer info: $e');
    }
  }

  void _parsePeerInfo(Map<String, dynamic> res) {
    if (!mounted) return;
    setState(() {
      // Last Seen Privacy
      final lsPrivacy = res['privacy_last_seen'] as String? ?? 'everyone';
      if (lsPrivacy == 'everyone') {
        _canShowPresence = true;
        if (res['last_seen'] != null) {
          _lastSeen = DateTime.parse(res['last_seen']).toLocal();
        }
      } else {
        _canShowPresence = false;
        _lastSeen = null;
      }

      // Profile Photo Privacy
      final ppPrivacy = res['privacy_profile_photo'] as String? ?? 'everyone';
      if (ppPrivacy == 'everyone') {
        _avatarUrl = res['avatar_url'] as String?;
      } else {
        _avatarUrl = null;
      }

      // Read Receipt Privacy
      final rrPrivacy = res['privacy_read_receipts'] as String? ?? 'everyone';
      _canShowReadReceipts = rrPrivacy == 'everyone';
    });
  }

  void _onScroll() {
    final show = _scroll.offset > 200;
    if (show != _showScrollToBottom) {
      if (!show) _newMessagesCount = 0;
      setState(() => _showScrollToBottom = show);
    }

    // Pagination: trigger loadMore when near the 'top' (maxScrollExtent in reverse list)
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
      ref.read(aiChatProvider(widget.peerId).notifier).loadMore();
    }
  }

  // ... inside build method, pass _lastSeen to _ChatAppBar ...
  // ... inside _ChatAppBar definition ...

  // We will do this in multiple steps or a larger replace if context allows.
  // Let's do the State changes and _fetchLastSeen first.

  void _scrollToBottom() {
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  // Reversed ListView handles bottom focus and keyboard automatically
  // No manual _scrollToBottom needed for basic flow

  // ───────────────── Actions ─────────────────

  Future<void> _sendText() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    setState(() => _hasText = false);
    await ref.read(aiChatProvider(_roomId).notifier).sendText(text);
  }

  Future<void> _sendSuggestion(String text) async {
    await ref.read(aiChatProvider(_roomId).notifier).sendText(text);
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;

      final res = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              MediaPreviewScreen(file: File(picked.path), isImage: true),
        ),
      );

      if (res != null && res is Map && res['send'] == true && mounted) {
        await ref
            .read(aiChatProvider(_roomId).notifier)
            .sendImageFile(
              File(picked.path),
              isViewOnce: res['isViewOnce'] ?? false,
            );
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Future<void> _pickCamera() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.camera);
      if (picked == null || !mounted) return;

      final res = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              MediaPreviewScreen(file: File(picked.path), isImage: true),
        ),
      );

      if (res != null && res is Map && res['send'] == true && mounted) {
        await ref
            .read(aiChatProvider(_roomId).notifier)
            .sendImageFile(
              File(picked.path),
              isViewOnce: false, // Disabled view once for AI chat
            );
      }
    } catch (e) {
      debugPrint('Error capturing image: $e');
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles();
      if (result == null || !mounted) return;

      final path = result.files.single.path;
      if (path == null) return;

      final ext = path.split('.').last.toLowerCase();
      final isImage = ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext);

      final res = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MediaPreviewScreen(
            file: File(path),
            isImage: isImage,
            allowViewOnce: false,
          ),
        ),
      );

      if (res != null && res is Map && res['send'] == true && mounted) {
        await ref
            .read(aiChatProvider(_roomId).notifier)
            .sendFileMessage(File(path));
      }
    } catch (e) {
      debugPrint('Error picking file: $e');
    }
  }

  void _showAttachmentMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _AttachmentOption(
                    icon: Icons.image_rounded,
                    label: 'Gallery',
                    color: Colors.purple,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage();
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.insert_drive_file_rounded,
                    label: 'Document',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.pop(context);
                      _pickFile();
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.insert_drive_file_rounded,
                    label: 'Document',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.pop(context);
                      _pickFile();
                    },
                  ),
                  // Contact removed per request
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _timeLabel(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    final ap = t.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ap';
  }

  void _showMessageInfo(ChatMessage message) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MessageInfoScreen(
          message: message,
          peerName: widget.name,
          peerAvatar: widget.avatarUrl,
          peerId: widget.peerId,
        ),
      ),
    );
  }

  // ───────────────── UI ─────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiChatProvider(widget.peerId));
    // Find the latest message sent by me that has been seen by the peer
    String? lastReadId;

    // NO FILTERING based on search query here. We want to show all messages.
    final visibleMessages = state.messages.where((m) => !m.isRevoked).toList();

    if (visibleMessages.isNotEmpty && _canShowReadReceipts) {
      // Find the latest message sent by me that has been seen.
      // logic: If there is a NEWER message from the peer (received after my message),
      // effectively the "Seen" label is redundant (or user requested to hide it).
      for (final m in visibleMessages) {
        if (!m.isMe) {
          // Found a newer message from someone else -> hide "Seen" on older messages
          break;
        }
        if (m.isMe && m.status == ChatDeliveryStatus.seen) {
          lastReadId = m.id;
          break;
        }
      }
    }

    ref.listen(aiChatProvider(widget.peerId), (prev, next) {
      if (prev != null && next.messages.length > prev.messages.length) {
        final firstNext = next.messages.isNotEmpty ? next.messages.first : null;
        final firstPrev = prev.messages.isNotEmpty ? prev.messages.first : null;

        // Only scroll to bottom if a NEW message was added at the START of the list (index 0)
        // AND it's a message sent by "me".
        if (firstNext != null && firstNext.id != firstPrev?.id) {
          if (!firstNext.isMe && _showScrollToBottom) {
            _newMessagesCount++;
          }
          if (firstNext.isMe) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _scrollToBottom(),
            );
          }
        }
      }
    });

    final List<dynamic> items = [];
    for (int i = 0; i < visibleMessages.length; i++) {
      final m = visibleMessages[i];
      items.add(m);

      final next = i + 1 < visibleMessages.length
          ? visibleMessages[i + 1]
          : null;
      if (next == null || !DateUtils.isSameDay(m.timestamp, next.timestamp)) {
        items.add(m.timestamp);
      }
    }

    // Add typing bubbles at the bottom (beginning of reversed list)
    if (state.typingUsers.isNotEmpty) {
      // Sort or just take values.
      // For now, show all typing users stacked.
      for (final entry in state.typingUsers.entries) {
        final name = entry.value;
        // Avoid showing bubble for self (already filtered in notifier, but good to be safe)
        items.insert(
          0,
          _TypingBubble(
            key: ValueKey('typing_${entry.key}'),
            isGroup: widget.isGroup,
            name: name,
          ),
        );
      }
    }

    final bottom = MediaQuery.viewPaddingOf(context).bottom;

    return SystemUIHandler(
      scaffoldBackgroundColor: Theme.of(context).scaffoldBackgroundColor,
      extendBodyBehindAppBar: true,
      appBar: _ChatAppBar(
        name: widget.name,
        profileName: state.peerName,
        peerId: widget.peerId,
        phone: widget.phone,
        avatarUrl: _avatarUrl,
        isGroup: widget.isGroup,
        isStranger: state.isStranger,
        isSearching: _isSearching,
        lastSeen: _lastSeen,
        searchController: _searchController,
        onSearchChanged: _onSearchChanged,
        onToggleSearch: _clearSearch,
        onNextMatch: _nextMatch,
        onPrevMatch: _prevMatch,
        currentMatchIndex: _currentMatchIndex,
        totalMatches: _searchResults.length,
        onInfoResult: (result) {
          if (result == 'search_messages') {
            setState(() => _isSearching = true);
          }
        },
        onNewChat: () async {
          // Confirm dialog if needed? Or just wipe.
          // User requested "New Chat", usually implies clearing context.
          await ref.read(aiChatProvider(_roomId).notifier).clearChat();
        },
        canShowPresence: _canShowPresence,
        heroTag: widget.heroTag,
      ),
      floatingActionButton: _buildFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF4F46E5), // Indigo
              Theme.of(context).primaryColor, // Brand Color
              const Color(0xFF7C3AED), // Violet
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Decorative background elements
            Positioned(
              top: -100,
              right: -50,
              child: CircleAvatar(
                radius: 120,
                backgroundColor: Colors.white.withOpacity(0.08),
              ),
            ),
            Positioned(
              bottom: 150,
              left: -40,
              child: CircleAvatar(
                radius: 100,
                backgroundColor: Colors.white.withOpacity(0.05),
              ),
            ),
            // Subtle Pattern Overlay
            Positioned.fill(
              child: Opacity(
                opacity: 0.12,
                child: Image.network(
                  "https://www.transparenttextures.com/patterns/carbon-fibre.png",
                  repeat: ImageRepeat.repeat,
                ),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    if (state.showStrangerOptions)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 20,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          border: Border(
                            bottom: BorderSide(
                              color: Theme.of(
                                context,
                              ).dividerColor.withOpacity(0.1),
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              "The sender is not in your contacts",
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (state.peerName != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                "Heylo Profile: ${state.peerName}",
                                style: TextStyle(
                                  color: Theme.of(context).primaryColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ElevatedButton(
                                  onPressed: () => ref
                                      .read(aiChatProvider(_roomId).notifier)
                                      .blockStranger(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(
                                      context,
                                    ).colorScheme.error,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                  ),
                                  child: const Text("Block"),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: () async {
                                    final contact = Contact()
                                      ..phones = [Phone(widget.phone)];
                                    await FlutterContacts.openExternalInsert(
                                      contact,
                                    );
                                    ref
                                        .read(aiChatProvider(_roomId).notifier)
                                        .refreshStrangerStatus();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(
                                      context,
                                    ).primaryColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                  ),
                                  child: const Text("Add"),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () => ref
                                      .read(aiChatProvider(_roomId).notifier)
                                      .ignoreStranger(),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                  ),
                                  child: const Text("Continue"),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        child: visibleMessages.isEmpty
                            ? (state.isPaginating
                                  ? const _ChatShimmer()
                                  : _AiEmptyChatState(
                                      onSuggestionSelected: _sendSuggestion,
                                    ))
                            : NotificationListener<ScrollNotification>(
                                onNotification: (notification) {
                                  if (notification
                                      is ScrollUpdateNotification) {
                                    final metrics = notification.metrics;
                                    if (metrics.pixels >=
                                        metrics.maxScrollExtent - 500) {
                                      ref
                                          .read(
                                            aiChatProvider(_roomId).notifier,
                                          )
                                          .loadMore();
                                    }
                                  }
                                  return false;
                                },
                                child: ListView.builder(
                                  controller: _scroll,
                                  cacheExtent: 4000,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  physics: const BouncingScrollPhysics(),
                                  reverse: true,
                                  itemCount:
                                      items.length +
                                      (state.isPaginating || !state.hasMore
                                          ? 1
                                          : 0),
                                  itemBuilder: (_, i) {
                                    if (i == items.length) {
                                      if (state.isPaginating) {
                                        return const Center(
                                          child: Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 20,
                                            ),
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.blueAccent,
                                            ),
                                          ),
                                        );
                                      }
                                      if (!state.hasMore &&
                                          visibleMessages.length >= 10) {
                                        return Center(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 20,
                                            ),
                                            child: Text(
                                              "All messages loaded",
                                              style: TextStyle(
                                                color: Theme.of(
                                                  context,
                                                ).disabledColor,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    }
                                    final item = items[i];

                                    if (item is Widget)
                                      return item; // For TypingBubble

                                    if (item is DateTime) {
                                      return _DateSeparator(date: item);
                                    }

                                    final m = item as ChatMessage;

                                    // Check Previous (Older, Above)
                                    bool isFirst = true;
                                    if (i + 1 < items.length) {
                                      final prev = items[i + 1];
                                      if (prev is ChatMessage &&
                                          prev.senderId == m.senderId &&
                                          DateUtils.isSameDay(
                                            prev.timestamp,
                                            m.timestamp,
                                          )) {
                                        isFirst = false;
                                      }
                                    }

                                    // Check Next (Newer, Below)
                                    bool isLast = true;
                                    if (i > 0) {
                                      final next = items[i - 1];
                                      if (next is ChatMessage &&
                                          next.senderId == m.senderId &&
                                          DateUtils.isSameDay(
                                            next.timestamp,
                                            m.timestamp,
                                          )) {
                                        isLast = false;
                                      }
                                    }

                                    final isHighlighted =
                                        m.id == _highlightedMessageId;
                                    return SwipeToReply(
                                      onReply: () => ref
                                          .read(
                                            aiChatProvider(_roomId).notifier,
                                          )
                                          .setReplyingTo(m),
                                      child: _MessageBubble(
                                        key: _messageKeys.putIfAbsent(
                                          m.id,
                                          () => GlobalKey(),
                                        ),
                                        message: m,
                                        timeLabel: _timeLabel(m.timestamp),
                                        onInfo: () => _showMessageInfo(m),
                                        onReplyTap: _scrollToMessage,
                                        isHighlighted: isHighlighted,
                                        showSeenStatus: m.id == lastReadId,
                                        highlightText:
                                            _isSearching &&
                                                _searchQuery.isNotEmpty
                                            ? _searchQuery
                                            : null,
                                        isGroup: widget.isGroup,
                                        isFirstInSequence: isFirst,
                                        isLastInSequence: isLast,
                                        shouldAnimate:
                                            !m.isMe &&
                                            m.type == ChatMessageType.text &&
                                            !_animatedMessages.contains(m.id),
                                        onAnimationEnd: () {
                                          _animatedMessages.add(m.id);
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        left: 8,
                        right: 8,
                        bottom: bottom == 0 ? 10 : bottom,
                      ),
                      child: state.isLeftGroup
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'You left this group',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface.withOpacity(0.5),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : _ChatInputBar(
                              peerId: _roomId,
                              controller: _input,
                              hasText: _hasText,
                              onChanged: (v) {
                                setState(() => _hasText = v.trim().isNotEmpty);
                                ref
                                    .read(aiChatProvider(_roomId).notifier)
                                    .setTyping(v.trim().isNotEmpty);
                              },
                              onSend: _sendText,
                              onShowAttachments: _showAttachmentMenu,
                              onCamera: _pickCamera,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildFab() {
    if (!_showScrollToBottom) return null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 80),
      child: Badge(
        backgroundColor: Theme.of(context).colorScheme.primary,
        isLabelVisible: _newMessagesCount > 0,
        label: Text(
          '$_newMessagesCount',
          style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
        ),
        child: SizedBox(
          width: 40,
          height: 40,
          child: FloatingActionButton(
            onPressed: _scrollToBottom,
            backgroundColor: Theme.of(context).cardColor,
            elevation: 4,
            mini: true,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Theme.of(context).colorScheme.primary,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────── AppBar ─────────────────

class _ChatAppBar extends ConsumerWidget implements PreferredSizeWidget {
  final String name;
  final String? profileName;
  final String peerId;
  final String phone;
  final String? avatarUrl;
  final bool isGroup;
  final bool isStranger;
  final bool isSearching;
  final DateTime? lastSeen;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onToggleSearch;
  final VoidCallback? onNextMatch;
  final VoidCallback? onPrevMatch;
  final int totalMatches;
  final int currentMatchIndex;

  final Function(dynamic)? onInfoResult;
  final bool canShowPresence;
  final String? heroTag;
  final VoidCallback? onNewChat;

  const _ChatAppBar({
    required this.name,
    this.profileName,
    required this.peerId,
    required this.phone,
    this.avatarUrl,
    required this.isGroup,
    required this.isStranger,
    required this.isSearching,
    this.lastSeen,
    required this.searchController,
    required this.onSearchChanged,
    required this.onToggleSearch,
    this.onNextMatch,
    this.onPrevMatch,
    this.totalMatches = 0,
    this.currentMatchIndex = 0,
    this.onInfoResult,
    required this.canShowPresence,
    this.heroTag,
    this.onNewChat,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Premium AI Header
    return AppBar(
      backgroundColor: Colors.white.withOpacity(0.03), // Subtle glass tint
      elevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(
          Icons.arrow_back_ios_new_rounded,
          color: Colors.white,
          size: 20,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // AI Sparkle Icon
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [Colors.purpleAccent, Colors.blueAccent],
            ).createShader(bounds),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
          ),
          const SizedBox(width: 8),
          const Text(
            "Heylo AI",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
      actions: [
        if (isSearching)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 48),
              child: TextField(
                controller: searchController,
                onChanged: onSearchChanged,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search...',
                  hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),

        IconButton(
          icon: Icon(
            isSearching ? Icons.close_rounded : Icons.search_rounded,
            color: Colors.white70,
          ),
          onPressed: onToggleSearch,
        ),
        // If not searching, maybe a "Clean History" button?
        if (!isSearching)
          IconButton(
            icon: const Icon(Icons.add_comment_rounded, color: Colors.white70),
            onPressed: onNewChat,
            tooltip: 'New Chat',
          ),
      ],
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withOpacity(0.08),
                  width: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────── Message Bubble ─────────────────

class _MessageBubble extends ConsumerWidget {
  const _MessageBubble({
    super.key,
    required this.message,
    required this.timeLabel,
    required this.onInfo,
    required this.onReplyTap,
    this.isHighlighted = false,
    this.highlightText,
    this.showSeenStatus = false,
    this.isGroup = false,
    this.isFirstInSequence = true,
    this.isLastInSequence = true,
    this.shouldAnimate = false,
    this.onAnimationEnd,
  });

  final ChatMessage message;
  final String timeLabel;
  final VoidCallback onInfo;
  final Function(String) onReplyTap;
  final bool isHighlighted;
  final String? highlightText;
  final bool showSeenStatus;
  final bool isGroup;
  final bool isFirstInSequence;
  final bool isLastInSequence;
  final bool shouldAnimate;
  final VoidCallback? onAnimationEnd;

  void showMenu(BuildContext context, WidgetRef ref) {
    const emojis = ['❤️', '😂', '😮', '😢', '😡', '👍'];
    final notifier = ref.read(aiChatProvider(message.chatId).notifier);
    final myId = ref.read(authProvider).userId;

    // Find current reaction
    String? currentReaction;
    if (myId != null) {
      for (final entry in message.reactions.entries) {
        if (entry.value.contains(myId)) {
          currentReaction = entry.key;
          break;
        }
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      isScrollControlled: true,
      builder: (sheetContext) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(sheetContext).cardColor.withOpacity(0.9),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext).dividerColor.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),
                // Reactions Bar
                Container(
                  height: 60,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext).colorScheme.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Theme.of(
                        sheetContext,
                      ).dividerColor.withOpacity(0.1),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: emojis.map((emoji) {
                      final isSelected = emoji == currentReaction;
                      return GestureDetector(
                        onTap: () {
                          notifier.toggleReaction(message.id, emoji);
                          Navigator.pop(sheetContext);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Theme.of(
                                    sheetContext,
                                  ).colorScheme.primary.withOpacity(0.2)
                                : Colors.transparent,
                            shape: BoxShape.circle,
                            border: isSelected
                                ? Border.all(
                                    color: Theme.of(
                                      sheetContext,
                                    ).colorScheme.primary.withOpacity(0.5),
                                    width: 1.5,
                                  )
                                : null,
                          ),
                          child: Transform.scale(
                            scale: isSelected ? 1.2 : 1.0,
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 28),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 24),
                // Actions List
                _ActionItem(
                  icon: Icons.reply_rounded,
                  label: 'Reply',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    notifier.setReplyingTo(message);
                  },
                ),
                if (message.type == ChatMessageType.text)
                  _ActionItem(
                    icon: Icons.copy_rounded,
                    label: 'Copy',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      Clipboard.setData(ClipboardData(text: message.content));
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        const SnackBar(content: Text('Copied to clipboard')),
                      );
                    },
                  ),
                _ActionItem(
                  icon: Icons.delete_outline_rounded,
                  label: 'Delete for Me',
                  isDestructive: true,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    notifier.deleteForMe(message.id);
                  },
                ),
                if (message.isMe && message.type != ChatMessageType.call)
                  _ActionItem(
                    icon: Icons.delete_sweep_rounded,
                    label: 'Unsend (Delete for Everyone)',
                    isDestructive: true,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      notifier.deleteForEveryone(message);
                    },
                  ),
                if (message.isMe)
                  _ActionItem(
                    icon: Icons.info_outline_rounded,
                    label: 'Message Info',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      onInfo();
                    },
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMe = message.isMe;

    // Bubble Width calculation
    final width = MediaQuery.sizeOf(context).width;

    return RepaintBoundary(
      child: Container(
        margin: EdgeInsets.only(
          bottom: (isLastInSequence ? 12 : 2),
          left: isMe ? 60 : 8,
          right: isMe ? 16 : 8,
        ),
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            // Sender Name (Only for Group or AI if desired)
            if (message.chatId == 'heylo_ai' && !isMe) ...[
              Padding(
                padding: const EdgeInsets.only(left: 12, bottom: 4),
                child: Text(
                  "Heylo AI",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.purpleAccent.shade100,
                  ),
                ),
              ),
            ],

            GestureDetector(
              onLongPress: null, // Disabled per user request
              onDoubleTap: () => ref
                  .read(aiChatProvider(message.chatId).notifier)
                  .toggleReaction(message.id, '❤️'),
              child: Container(
                constraints: BoxConstraints(maxWidth: width * 0.75),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  // AI: Glassmorphic Dark, Me: Vibrant Gradient
                  gradient: isMe
                      ? const LinearGradient(
                          colors: [Color(0xFF6A11CB), Color(0xFF2575FC)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: isMe ? null : Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(isMe ? 20 : 4),
                    bottomRight: Radius.circular(isMe ? 4 : 20),
                  ),
                  border: isMe
                      ? null
                      : Border.all(
                          color: Colors.white.withOpacity(0.1),
                          width: 1,
                        ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Replied Message Preview
                    if (message.repliedTo != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                          border: Border(
                            left: BorderSide(
                              color: isMe
                                  ? Colors.white70
                                  : Colors.purpleAccent,
                              width: 4,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              message.repliedTo?.senderName ?? 'Unknown',
                              style: TextStyle(
                                color: isMe
                                    ? Colors.white.withOpacity(0.9)
                                    : Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              message.repliedTo?.type == ChatMessageType.text
                                  ? message.repliedTo?.content ?? ''
                                  : 'Media',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isMe
                                    ? Colors.white.withOpacity(0.7)
                                    : Colors.white54,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Content
                    _buildContent(context, isMe),
                    const SizedBox(height: 4),
                    // Footer (Time + Status)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (isHighlighted && highlightText != null)
                          Text(
                            "Matches: $highlightText",
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.yellowAccent,
                            ),
                          ),
                        Text(
                          timeLabel,
                          style: TextStyle(
                            fontSize: 10,
                            color: isMe ? Colors.white70 : Colors.white38,
                          ),
                        ),
                        if (isMe && showSeenStatus) ...[
                          const SizedBox(width: 4),
                          Icon(
                            message.status == ChatDeliveryStatus.seen
                                ? Icons.done_all_rounded
                                : Icons.check_rounded,
                            size: 14,
                            color: message.status == ChatDeliveryStatus.seen
                                ? Colors
                                      .lightBlueAccent // Blue ticks for read
                                : Colors.white70,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Reactions Overlay
            if (message.reactions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 4,
                  children: message.reactions.entries.map((e) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(color: Colors.black12, blurRadius: 4),
                        ],
                      ),
                      child: Text(
                        "${e.key} ${e.value.length}",
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, bool isMe) {
    // TEXT
    if (message.type == ChatMessageType.text) {
      // Basic Text support - Markdown could be added here
      // Markdown Support for AI formatting
      return MarkdownBody(
        data: message.content,
        selectable: true,
        styleSheet: MarkdownStyleSheet(
          p: TextStyle(
            fontSize: 15,
            color: isMe ? Colors.white : Colors.white.withOpacity(0.9),
            height: 1.4,
          ),
          tableBody: TextStyle(
            color: isMe ? Colors.white : Colors.white.withOpacity(0.9),
            fontSize: 13, // Smaller font for table content
          ),
          tableHead: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
          tableCellsPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 4,
          ),
          strong: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          listBullet: TextStyle(
            color: isMe ? Colors.white : Colors.white.withOpacity(0.9),
          ),
          blockquote: TextStyle(
            color: isMe ? Colors.white70 : Colors.white60,
            fontStyle: FontStyle.italic,
          ),
          code: TextStyle(
            backgroundColor: Colors.black.withOpacity(0.3),
            color: Colors.white,
            fontFamily: 'monospace',
          ),
          codeblockDecoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
    }

    // IMAGE
    if (message.type == ChatMessageType.image) {
      return GestureDetector(
        onTap: onInfo, // Or open viewer
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Hero(
            tag: 'img_${message.id}',
            child: Image.file(File(message.content), fit: BoxFit.cover),
          ),
        ),
      );
    }

    // FALLBACK
    return Text(
      "Unsupported message type: ${message.type.name}",
      style: const TextStyle(
        fontStyle: FontStyle.italic,
        color: Colors.white54,
      ),
    );
  }
}

class _ReplyInputPreview extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback onCancel;
  const _ReplyInputPreview({required this.message, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(12),
        topRight: Radius.circular(12),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.8),
            border: const Border(bottom: BorderSide(color: Colors.white10)),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 36,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message.isMe
                          ? 'Replying to You'
                          : 'Replying to ${message.senderName}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message.type == ChatMessageType.text
                          ? message.content
                          : (message.type == ChatMessageType.voice &&
                                message.voiceDuration != null)
                          ? '🎤 Voice Message (${message.voiceDuration!.inSeconds}s)'
                          : message.type == ChatMessageType.image
                          ? '📷 Image'
                          : message.type == ChatMessageType.file
                          ? '📁 Document'
                          : message.type == ChatMessageType.contact
                          ? '👤 Contact: ${message.content.split('|').first}'
                          : '[${message.type.name}]',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withOpacity(0.5),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (message.type == ChatMessageType.image) ...[
                const SizedBox(width: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    message.content,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              IconButton(
                onPressed: onCancel,
                icon: Icon(
                  Icons.close_rounded,
                  size: 22,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                splashRadius: 24,
                tooltip: 'Cancel Reply',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatInputBar extends ConsumerStatefulWidget {
  final String peerId;
  final TextEditingController controller;
  final bool hasText;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onShowAttachments;
  final VoidCallback onCamera;

  const _ChatInputBar({
    required this.peerId,
    required this.controller,
    required this.hasText,
    required this.onChanged,
    required this.onSend,
    required this.onShowAttachments,
    required this.onCamera,
  });
  @override
  ConsumerState<_ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends ConsumerState<_ChatInputBar> {
  @override
  Widget build(BuildContext context) {
    if (ref.watch(aiChatProvider(widget.peerId)).isBlocked) {
      return buildBlockedUI(context);
    }

    final replyingTo = ref.watch(aiChatProvider(widget.peerId)).replyingTo;

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 24),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A35).withAlpha(220),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withOpacity(0.12), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (replyingTo != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4, left: 4, right: 4),
                  child: _ReplyInputPreview(
                    message: replyingTo,
                    onCancel: () => ref
                        .read(aiChatProvider(widget.peerId).notifier)
                        .setReplyingTo(null),
                  ),
                ),
              Row(
                children: [
                  _CircleIconButton(
                    icon: Icons.add_rounded,
                    iconColor: Colors.white,
                    color: Colors.white.withOpacity(0.1),
                    onTap: widget.onShowAttachments,
                  ),
                  const SizedBox(width: 4),
                  _CircleIconButton(
                    icon: Icons.camera_alt_rounded,
                    iconColor: Colors.white,
                    color: Colors.white.withOpacity(0.1),
                    onTap: widget.onCamera,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: widget.controller,
                      onChanged: widget.onChanged,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: "Ask Heylo AI...",
                        hintStyle: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _PrimaryActionButton(
                    isSend: widget.hasText,
                    onTap: widget.onSend,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildBlockedUI(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'You blocked this contact',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () {
              ref.read(aiChatProvider(widget.peerId).notifier).unblockUser();
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: const Text(
                'Unblock',
                style: TextStyle(
                  color: Colors.blueAccent,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? color;

  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.iconColor,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color:
              color ??
              Theme.of(context).colorScheme.onSurface.withOpacity(0.06),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          color: iconColor ?? Theme.of(context).colorScheme.onSurface,
          size: 24,
        ),
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  final bool isSend;
  final VoidCallback? onTap;

  const _PrimaryActionButton({required this.isSend, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isSend ? Colors.white : Colors.white.withOpacity(0.1),
          boxShadow: isSend
              ? [
                  BoxShadow(
                    color: Colors.white.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Icon(
          isSend ? Icons.send_rounded : Icons.auto_awesome_rounded,
          color: isSend ? Colors.indigo : Colors.white.withOpacity(0.5),
          size: 20,
        ),
      ),
    );
  }
}

class _DateSeparator extends StatelessWidget {
  final DateTime date;
  const _DateSeparator({required this.date});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 24),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurface.withOpacity(.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(.1),
          ),
        ),
        child: Text(
          formatDate(date),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  String formatDate(DateTime d) {
    if (DateUtils.isSameDay(d, DateTime.now())) return "TODAY";
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    if (DateUtils.isSameDay(d, yesterday)) return "YESTERDAY";

    final months = [
      "JAN",
      "FEB",
      "MAR",
      "APR",
      "MAY",
      "JUN",
      "JUL",
      "AUG",
      "SEP",
      "OCT",
      "NOV",
      "DEC",
    ];
    return "${d.day} ${months[d.month - 1]} ${d.year}";
  }
}

class _AttachmentOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _AttachmentOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.2),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _ChatShimmer extends StatelessWidget {
  const _ChatShimmer();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Shimmer.fromColors(
      baseColor: isDark
          ? Colors.white.withOpacity(0.04)
          : Colors.grey.withOpacity(0.3),
      highlightColor: isDark
          ? Colors.white.withOpacity(0.08)
          : Colors.grey.withOpacity(0.1),
      period: const Duration(milliseconds: 1500),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        itemCount: 15,
        itemBuilder: (_, i) {
          final isMe = i % 3 == 0;
          return Align(
            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              width: 120 + (i % 7) * 30.0,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16).copyWith(
                  bottomRight: isMe ? const Radius.circular(0) : null,
                  bottomLeft: !isMe ? const Radius.circular(0) : null,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class SwipeToReply extends StatefulWidget {
  final Widget child;
  final VoidCallback onReply;

  const SwipeToReply({super.key, required this.child, required this.onReply});

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply>
    with SingleTickerProviderStateMixin {
  late AnimationController controller;
  double dragOffset = 0;
  double lastDragOffset = 0;
  bool triggered = false;

  @override
  void initState() {
    super.initState();
    controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 300),
        )..addListener(() {
          setState(() {
            dragOffset = lastDragOffset * (1.0 - controller.value);
          });
        });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void onHorizontalDragUpdate(DragUpdateDetails details) {
    if (details.delta.dx < 0) {
      // Swiping left
      setState(() {
        dragOffset += details.delta.dx;
        if (dragOffset < -60 && !triggered) {
          triggered = true;
          HapticFeedback.lightImpact();
        }
      });
    }
  }

  void onHorizontalDragEnd(DragEndDetails details) {
    if (triggered) {
      widget.onReply();
    }

    // Smoothly animate back to 0
    lastDragOffset = dragOffset;
    controller.forward(from: 0);

    setState(() {
      triggered = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragUpdate: onHorizontalDragUpdate,
      onHorizontalDragEnd: onHorizontalDragEnd,
      behavior: HitTestBehavior.translucent,
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 24),
            child: AnimatedOpacity(
              opacity: dragOffset < -40 ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 100),
              child: Icon(
                Icons.reply_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(dragOffset.clamp(-80, 0), 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _ReactionPill extends StatefulWidget {
  final Map<String, List<String>> reactions;
  final VoidCallback onTap;

  const _ReactionPill({
    super.key,
    required this.reactions,
    required this.onTap,
  });

  @override
  State<_ReactionPill> createState() => _ReactionPillState();
}

class _ReactionPillState extends State<_ReactionPill>
    with SingleTickerProviderStateMixin {
  late AnimationController controller;
  late Animation<double> scaleAnimation;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    scaleAnimation = CurvedAnimation(
      parent: controller,
      curve: Curves.elasticOut,
    );
    controller.forward();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: scaleAnimation,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Theme.of(context).dividerColor.withOpacity(0.1),
              width: 0.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Wrap(
            spacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...widget.reactions.entries.map((entry) {
                return Text(entry.key, style: const TextStyle(fontSize: 12));
              }),
              if (widget.reactions.values.any((u) => u.length > 1) ||
                  widget.reactions.length > 3)
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Text(
                    '${widget.reactions.values.expand((e) => e).length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  const _ActionItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isDestructive
              ? Colors.redAccent.withOpacity(0.1)
              : Theme.of(context).colorScheme.surface,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: isDestructive
              ? Colors.redAccent
              : Theme.of(context).colorScheme.onSurface,
          size: 20,
        ),
      ),
      title: Text(
        label,
        style: TextStyle(
          color: isDestructive
              ? Colors.redAccent
              : Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w500,
          fontSize: 15,
        ),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  final bool isGroup;
  final String name;

  const _TypingBubble({super.key, required this.isGroup, required this.name});

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with TickerProviderStateMixin {
  late AnimationController controller;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        // margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 14),
        constraints: const BoxConstraints(maxWidth: 100),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.isGroup && widget.name.isNotEmpty) ...[
              Text(
                widget.name,
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (index) {
                return FadeTransition(
                  opacity: DelayTween(begin: 0.2, end: 1.0, delay: index * 0.2)
                      .animate(
                        CurvedAnimation(
                          parent: controller,
                          curve: Curves.easeInOut,
                        ),
                      ),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withOpacity(0.6),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class DelayTween extends Tween<double> {
  final double delay;
  DelayTween({super.begin, super.end, required this.delay});

  @override
  double lerp(double t) {
    return super.lerp((math.sin((t - delay) * 2 * math.pi) + 1) / 2);
  }
}

class _AiEmptyChatState extends StatelessWidget {
  final Function(String) onSuggestionSelected;

  const _AiEmptyChatState({required this.onSuggestionSelected});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggestions = [
      "Tell me a fun fact 💡",
      "Write a haiku about code 🌸",
      "Explain quantum physics ⚛️",
      "Draft a polite email ✉️",
      "Give me 5 trip ideas ✈️",
      "Tell me a joke 😂",
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "How can I help you?",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "I'm your AI assistant, ready to help with writing, planning, or just chatting.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
                fontSize: 15,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 48),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: suggestions.map((text) {
                return InkWell(
                  onTap: () => onSuggestionSelected(text),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.dividerColor.withOpacity(0.1),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        color: theme.primaryColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
