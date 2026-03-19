// lib/features/explore/views/community_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';

import '../models/community_models.dart';
import '../view_models/community_notifier.dart';
import 'community_chat_room.dart';

class CommunityDetailScreen extends ConsumerWidget {
  final String communityId;
  const CommunityDetailScreen({super.key, required this.communityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityAsync = ref.watch(communityDetailProvider(communityId));
    final theme = Theme.of(context);

    return communityAsync.when(
      data: (community) => Scaffold(
        body: SafeArea(
          top: false,
          child: CustomScrollView(
            slivers: [
              _buildAppBar(context, ref, community),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  community.name,
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 28,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "${community.memberCount} members · ${community.category}",
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurface
                                        .withOpacity(0.5),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (community.isVerified)
                            const Icon(
                              Icons.verified_rounded,
                              color: Colors.blue,
                              size: 28,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        community.description ??
                            "Welcome to ${community.name}.",
                        style: theme.textTheme.bodyLarge?.copyWith(
                          height: 1.5,
                          color: theme.colorScheme.onSurface.withOpacity(0.8),
                        ),
                      ),
                      const SizedBox(height: 24),
                      _buildActionButtons(context, ref, community),
                      const SizedBox(height: 32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Channels",
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          if (community.myRole == CommunityMemberRole.owner ||
                              community.myRole == CommunityMemberRole.admin)
                            IconButton(
                              onPressed: () =>
                                  _showCreateChannelSheet(context, ref),
                              icon: Icon(
                                Icons.add_circle_outline_rounded,
                                color: theme.primaryColor,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _ChannelsList(
                communityId: communityId,
                isMember: community.myRole != null,
                canManage:
                    community.myRole == CommunityMemberRole.owner ||
                    community.myRole == CommunityMemberRole.admin,
                communityName: community.name,
                communityAvatar: community.avatarUrl,
              ),
            ],
          ),
        ),
      ),
      loading: () => const _CommunityDetailShimmer(),
      error: (e, _) => Scaffold(body: Center(child: Text("Error: $e"))),
    );
  }

  Widget _buildAppBar(
    BuildContext context,
    WidgetRef ref,
    Community community,
  ) {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        background: community.bannerUrl != null
            ? Image.network(community.bannerUrl!, fit: BoxFit.cover)
            : Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Theme.of(context).primaryColor,
                      Theme.of(context).primaryColor.withOpacity(0.6),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(
                  Icons.hub_rounded,
                  color: Colors.white,
                  size: 80,
                ),
              ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        if (community.myRole == CommunityMemberRole.owner)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 20),
                    SizedBox(width: 12),
                    Text("Edit Community"),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.red,
                      size: 20,
                    ),
                    SizedBox(width: 12),
                    Text(
                      "Delete Community",
                      style: TextStyle(color: Colors.red),
                    ),
                  ],
                ),
              ),
            ],
            onSelected: (val) {
              if (val == 'delete') {
                _confirmDeleteCommunity(context, ref, community);
              } else if (val == 'edit') {
                _showEditCommunitySheet(context, ref, community);
              }
            },
          ),
      ],
    );
  }

  void _showEditCommunitySheet(
    BuildContext context,
    WidgetRef ref,
    Community community,
  ) {
    final theme = Theme.of(context);
    final nameController = TextEditingController(text: community.name);
    final descController = TextEditingController(text: community.description);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 32,
            top: 32,
            left: 24,
            right: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Edit Community",
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: "Community Name",
                  filled: true,
                  fillColor: theme.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: "Description",
                  filled: true,
                  fillColor: theme.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (nameController.text.isNotEmpty) {
                      await ref
                          .read(communityActionsProvider)
                          .updateCommunity(
                            communityId: communityId,
                            name: nameController.text.trim(),
                            description: descController.text.trim(),
                          );
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    "Save Changes",
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteCommunity(
    BuildContext context,
    WidgetRef ref,
    Community community,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Community"),
        content: Text(
          "Are you absolute sure you want to delete '${community.name}'? This will remove all channels, members, and messages forever.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await ref
                  .read(communityActionsProvider)
                  .deleteCommunity(communityId);
              if (context.mounted) {
                Navigator.pop(context); // close dialog
                Navigator.pop(context); // go back to communities list
              }
            },
            child: const Text(
              "Delete Forever",
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(
    BuildContext context,
    WidgetRef ref,
    Community community,
  ) {
    final isOwner = community.myRole == CommunityMemberRole.owner;
    final isMember = community.myRole != null;
    final theme = Theme.of(context);

    if (isOwner) {
      return SizedBox(
        width: double.infinity,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.primaryColor.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.primaryColor.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.admin_panel_settings_rounded,
                color: theme.primaryColor,
              ),
              const SizedBox(width: 12),
              const Text(
                "You are the owner of this community",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: isMember
          ? OutlinedButton(
              onPressed: () => _confirmLeaveCommunity(context, ref, community),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                side: BorderSide(color: Colors.grey.withOpacity(0.2)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                "Joined (Leave?)",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            )
          : ElevatedButton(
              onPressed: () =>
                  ref.read(communityActionsProvider).join(communityId),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: const Text(
                "Join Community",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
    );
  }

  void _confirmLeaveCommunity(
    BuildContext context,
    WidgetRef ref,
    Community community,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Leave Community"),
        content: Text("Are you sure you want to leave '${community.name}'?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(communityActionsProvider).leave(communityId);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("Leave", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showCreateChannelSheet(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final nameController = TextEditingController();
    final descController = TextEditingController();
    String type = 'text';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => SafeArea(
          top: false,
          child: Container(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 32,
              top: 32,
              left: 24,
              right: 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Create New Channel",
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    hintText: "Channel Name (e.g. general-chat)",
                    filled: true,
                    fillColor: theme.cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: descController,
                  decoration: InputDecoration(
                    hintText: "Description (optional)",
                    filled: true,
                    fillColor: theme.cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  "Channel Type",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _typeChip(
                      setState,
                      'text',
                      Icons.tag_rounded,
                      type,
                      (v) => type = v,
                    ),
                    const SizedBox(width: 8),
                    _typeChip(
                      setState,
                      'announcement',
                      Icons.campaign_rounded,
                      type,
                      (v) => type = v,
                    ),
                    const SizedBox(width: 8),
                    _typeChip(
                      setState,
                      'voice',
                      Icons.volume_up_rounded,
                      type,
                      (v) => type = v,
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (nameController.text.isNotEmpty) {
                        await ref
                            .read(communityActionsProvider)
                            .createChannel(
                              communityId: communityId,
                              name: nameController.text.trim(),
                              type: type,
                              description: descController.text.trim(),
                            );
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      "Create Channel",
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeChip(
    StateSetter setState,
    String value,
    IconData icon,
    String current,
    Function(String) onSelected,
  ) {
    final active = value == current;

    return GestureDetector(
      onTap: () {
        setState(() {
          onSelected(value);
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? Colors.blue.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? Colors.blue : Colors.grey.withOpacity(0.2),
            width: active ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: active ? Colors.blue : Colors.grey),
            const SizedBox(width: 6),
            Text(
              value[0].toUpperCase() + value.substring(1),
              style: TextStyle(
                color: active ? Colors.blue : Colors.grey,
                fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChannelsList extends ConsumerWidget {
  final String communityId;
  final bool isMember;
  final bool canManage;
  final String? communityName;
  final String? communityAvatar;

  const _ChannelsList({
    required this.communityId,
    required this.isMember,
    this.canManage = false,
    this.communityName,
    this.communityAvatar,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final channelsAsync = ref.watch(communityChannelsProvider(communityId));

    return channelsAsync.when(
      data: (channels) => SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final channel = channels[index];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 8,
            ),
            leading: _getChannelIcon(channel.type),
            title: Text(
              channel.name,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            subtitle: channel.description != null
                ? Text(channel.description!)
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canManage)
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, size: 20),
                    onPressed: () => _showChannelOptions(context, ref, channel),
                  ),
                isMember
                    ? const Icon(Icons.chevron_right_rounded)
                    : const Icon(Icons.lock_outline_rounded, size: 18),
              ],
            ),
            onTap: isMember
                ? () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CommunityChatRoom(
                          channelId: channel.id,
                          channelName: channel.name,
                          communityName: communityName,
                          communityAvatar: communityAvatar,
                        ),
                      ),
                    );
                  }
                : () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          "Join the community to access this channel",
                        ),
                      ),
                    );
                  },
          );
        }, childCount: channels.length),
      ),
      loading: () => const SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32.0),
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (e, _) => const SliverToBoxAdapter(
        child: Center(child: Text("Error loading channels")),
      ),
    );
  }

  void _showChannelOptions(
    BuildContext context,
    WidgetRef ref,
    CommunityChannel channel,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text("Edit Channel"),
              onTap: () {
                Navigator.pop(context);
                _showEditChannelSheet(context, ref, channel);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.red,
              ),
              title: const Text(
                "Delete Channel",
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(context);
                _confirmDeleteChannel(context, ref, channel);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showEditChannelSheet(
    BuildContext context,
    WidgetRef ref,
    CommunityChannel channel,
  ) {
    final theme = Theme.of(context);
    final nameController = TextEditingController(text: channel.name);
    final descController = TextEditingController(text: channel.description);
    String type = channel.type;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 32,
            top: 32,
            left: 24,
            right: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Edit Channel",
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  hintText: "Channel Name",
                  filled: true,
                  fillColor: theme.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                decoration: InputDecoration(
                  hintText: "Description",
                  filled: true,
                  fillColor: theme.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                "Channel Type",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _typeChip(
                    setState,
                    'text',
                    Icons.tag_rounded,
                    type,
                    (v) => type = v,
                  ),
                  const SizedBox(width: 8),
                  _typeChip(
                    setState,
                    'announcement',
                    Icons.campaign_rounded,
                    type,
                    (v) => type = v,
                  ),
                  const SizedBox(width: 8),
                  _typeChip(
                    setState,
                    'voice',
                    Icons.volume_up_rounded,
                    type,
                    (v) => type = v,
                  ),
                ],
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (nameController.text.isNotEmpty) {
                      await ref
                          .read(communityActionsProvider)
                          .updateChannel(
                            communityId: communityId,
                            channelId: channel.id,
                            name: nameController.text.trim(),
                            type: type,
                            description: descController.text.trim(),
                          );
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    "Save Changes",
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteChannel(
    BuildContext context,
    WidgetRef ref,
    CommunityChannel channel,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Channel"),
        content: Text(
          "Are you sure you want to delete #${channel.name}? This cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await ref
                  .read(communityActionsProvider)
                  .deleteChannel(
                    communityId: communityId,
                    channelId: channel.id,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _typeChip(
    StateSetter setState,
    String value,
    IconData icon,
    String current,
    Function(String) onSelected,
  ) {
    final active = value == current;

    return GestureDetector(
      onTap: () {
        setState(() {
          onSelected(value);
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? Colors.blue.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? Colors.blue : Colors.grey.withOpacity(0.2),
            width: active ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: active ? Colors.blue : Colors.grey),
            const SizedBox(width: 6),
            Text(
              value[0].toUpperCase() + value.substring(1),
              style: TextStyle(
                color: active ? Colors.blue : Colors.grey,
                fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _getChannelIcon(String type) {
    switch (type) {
      case 'announcement':
        return const Icon(Icons.campaign_rounded, color: Colors.orange);
      case 'voice':
        return const Icon(Icons.volume_up_rounded, color: Colors.green);
      case 'files':
        return const Icon(Icons.folder_open_rounded, color: Colors.blue);
      default:
        return const Icon(Icons.tag_rounded, color: Colors.purple);
    }
  }
}

class _CommunityDetailShimmer extends StatelessWidget {
  const _CommunityDetailShimmer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final baseColor = isDark ? Colors.white10 : Colors.grey[300]!;
    final highlightColor = isDark ? Colors.white24 : Colors.grey[100]!;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Shimmer.fromColors(
        baseColor: baseColor,
        highlightColor: highlightColor,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner Shimmer
              Container(height: 240, color: Colors.white),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Shimmer
                    Container(
                      width: 200,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Stats Shimmer
                    Container(
                      width: 140,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 32),
                    // Action Buttons Shimmer
                    Row(
                      children: List.generate(
                        2,
                        (index) => Expanded(
                          child: Container(
                            height: 50,
                            margin: EdgeInsets.only(right: index == 0 ? 12 : 0),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                    // Section Header Shimmer
                    Container(
                      width: 120,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Channels List Shimmer
                    ...List.generate(
                      4,
                      (index) => Container(
                        height: 70,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
