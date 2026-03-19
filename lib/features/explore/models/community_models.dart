// lib/features/explore/models/community_models.dart

enum CommunityMemberRole { owner, admin, moderator, member, guest }

class Community {
  final String id;
  final String name;
  final String? description;
  final String? avatarUrl;
  final String? bannerUrl;
  final String category;
  final int memberCount;
  final bool isVerified;
  final bool isPublic;
  final CommunityMemberRole? myRole;
  final DateTime createdAt;

  Community({
    required this.id,
    required this.name,
    this.description,
    this.avatarUrl,
    this.bannerUrl,
    required this.category,
    this.memberCount = 0,
    this.isVerified = false,
    this.isPublic = true,
    this.myRole,
    required this.createdAt,
  });

  factory Community.fromJson(Map<String, dynamic> json, {String? myUserId}) {
    // Map roles if joined data exists
    CommunityMemberRole? role;
    if (json['members'] != null && (json['members'] as List).isNotEmpty) {
      final memberData = (json['members'] as List).first;
      final roleStr = memberData['role'] as String? ?? 'member';
      role = CommunityMemberRole.values.firstWhere(
        (e) => e.name == roleStr,
        orElse: () => CommunityMemberRole.member,
      );
    }

    return Community(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      avatarUrl: json['avatar_url'],
      bannerUrl: json['banner_url'],
      category: json['category'] ?? 'General',
      memberCount: json['member_count'] ?? 0,
      isVerified: json['is_verified'] ?? false,
      isPublic: json['is_public'] ?? true,
      myRole: role,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class CommunityChannel {
  final String id;
  final String communityId;
  final String name;
  final String? description;
  final String type; // 'text', 'voice', 'announcement', 'files'
  final bool isPrivate;
  final DateTime createdAt;

  CommunityChannel({
    required this.id,
    required this.communityId,
    required this.name,
    this.description,
    required this.type,
    this.isPrivate = false,
    required this.createdAt,
  });

  factory CommunityChannel.fromJson(Map<String, dynamic> json) {
    return CommunityChannel(
      id: json['id'],
      communityId: json['community_id'],
      name: json['name'],
      description: json['description'],
      type: json['type'] ?? 'text',
      isPrivate: json['is_private'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class CommunityMember {
  final String id;
  final String communityId;
  final String userId;
  final CommunityMemberRole role;
  final DateTime joinedAt;
  final String? name; // Joined from users table
  final String? avatarUrl; // Joined from users table

  CommunityMember({
    required this.id,
    required this.communityId,
    required this.userId,
    required this.role,
    required this.joinedAt,
    this.name,
    this.avatarUrl,
  });

  factory CommunityMember.fromJson(Map<String, dynamic> json) {
    final roleStr = json['role'] as String? ?? 'member';
    return CommunityMember(
      id: json['id'],
      communityId: json['community_id'],
      userId: json['user_id'],
      role: CommunityMemberRole.values.firstWhere(
        (e) => e.name == roleStr,
        orElse: () => CommunityMemberRole.member,
      ),
      joinedAt: DateTime.parse(json['joined_at']),
      name: json['users']?['name'],
      avatarUrl: json['users']?['avatar_url'],
    );
  }
}
