// lib/features/explore/views/community_chat_room.dart

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/widgets/avatar_image.dart';
import '../../auth/view_model/notifiers/auth_notifier.dart';
import '../view_models/community_chat_notifier.dart';

class CommunityChatRoom extends ConsumerStatefulWidget {
  final String channelId;
  final String channelName;
  final String? communityName;
  final String? communityAvatar;

  const CommunityChatRoom({
    super.key,
    required this.channelId,
    required this.channelName,
    this.communityName,
    this.communityAvatar,
  });

  @override
  ConsumerState<CommunityChatRoom> createState() => _CommunityChatRoomState();
}

class _CommunityChatRoomState extends ConsumerState<CommunityChatRoom> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  void _send() {
    if (_controller.text.trim().isEmpty) return;
    ref
        .read(communityChatActionsProvider)
        .sendMessage(widget.channelId, _controller.text.trim());
    _controller.clear();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      await ref
          .read(communityChatActionsProvider)
          .sendImage(File(picked.path), widget.channelId);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result != null && result.files.single.path != null) {
      await ref
          .read(communityChatActionsProvider)
          .sendFile(File(result.files.single.path!), widget.channelId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatAsync = ref.watch(communityChatProvider(widget.channelId));
    final theme = Theme.of(context);
    final myId = ref.read(authProvider).userId;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            if (widget.communityAvatar != null)
              AvatarImage(url: widget.communityAvatar, radius: 18)
            else
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.primaryColor.withOpacity(0.1),
                child: Icon(
                  Icons.hub_rounded,
                  size: 20,
                  color: theme.primaryColor,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "# ${widget.channelName}",
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  if (widget.communityName != null)
                    Text(
                      widget.communityName!,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurface.withOpacity(0.5),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: chatAsync.when(
              data: (messages) => ListView.builder(
                controller: _scrollController,
                reverse: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final msg = messages[index];
                  final isMe = msg['sender_id'] == myId;
                  return _MessageBubble(message: msg, isMe: isMe);
                },
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text("Error: $e")),
            ),
          ),
          _buildInput(theme),
        ],
      ),
    );
  }

  Widget _buildInput(ThemeData theme) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: theme.primaryColor,
            ),
            onPressed: () => _showAttachmentMenu(),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _controller,
                maxLines: null,
                decoration: const InputDecoration(
                  hintText: "Message...",
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _send,
            child: CircleAvatar(
              backgroundColor: theme.primaryColor,
              child: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAttachmentMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildAttachmentItem(
                    Icons.image_rounded,
                    "Gallery",
                    Colors.purple,
                    _pickImage,
                  ),
                  _buildAttachmentItem(
                    Icons.camera_alt_rounded,
                    "Camera",
                    Colors.blue,
                    () {},
                  ),
                  _buildAttachmentItem(
                    Icons.insert_drive_file_rounded,
                    "File",
                    Colors.orange,
                    _pickFile,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentItem(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
      child: Column(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: color.withOpacity(0.1),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Map<String, dynamic> message;
  final bool isMe;

  const _MessageBubble({required this.message, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final type = message['type'] as String? ?? 'text';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMe) ...[
            AvatarImage(url: message['sender']?['avatar_url'], radius: 18),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isMe
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (!isMe)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      message['sender']?['name'] ?? "User",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: theme.primaryColor,
                      ),
                    ),
                  ),
                Container(
                  padding: type == 'text'
                      ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
                      : EdgeInsets.zero,
                  decoration: BoxDecoration(
                    color: isMe ? theme.primaryColor : theme.cardColor,
                    borderRadius: BorderRadius.circular(20).copyWith(
                      topLeft: isMe ? const Radius.circular(20) : Radius.zero,
                      bottomRight: isMe
                          ? Radius.zero
                          : const Radius.circular(20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _buildMessageContent(context),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatTime(message['created_at']),
                  style: TextStyle(
                    fontSize: 10,
                    color: theme.colorScheme.onSurface.withOpacity(0.3),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageContent(BuildContext context) {
    final type = message['type'] as String? ?? 'text';
    final content = message['content'] as String? ?? '';
    final mediaUrl = message['media_url'] as String?;

    switch (type) {
      case 'image':
        return GestureDetector(
          onTap: () {
            // Open viewer
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.network(
              mediaUrl ?? '',
              width: 250,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
            ),
          ),
        );
      case 'voice':
        return _VoicePlayer(url: mediaUrl ?? '');
      case 'file':
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.insert_drive_file_rounded, color: Colors.blue),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  content,
                  style: TextStyle(
                    color: isMe ? Colors.white : Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      default:
        return Text(
          content,
          style: TextStyle(
            color: isMe ? Colors.white : themeOf(context).colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        );
    }
  }

  ThemeData themeOf(BuildContext context) => Theme.of(context);

  String _formatTime(String? timestamp) {
    if (timestamp == null) return "";
    try {
      final date = DateTime.parse(timestamp).toLocal();
      return "${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
    } catch (_) {
      return "";
    }
  }
}

class _VoicePlayer extends StatefulWidget {
  final String url;
  const _VoicePlayer({required this.url});

  @override
  State<_VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<_VoicePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
            onPressed: () async {
              if (_isPlaying) {
                await _player.pause();
              } else {
                await _player.setUrl(widget.url);
                await _player.play();
              }
              setState(() => _isPlaying = !_isPlaying);
            },
          ),
          const SizedBox(width: 8),
          const Text(
            "Voice Message",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
