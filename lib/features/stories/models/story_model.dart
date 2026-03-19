// File: lib/features/stories/models/story_model.dart

import 'package:heylo/features/auth/models/user_model.dart';

class StoryModel {
  final String id;
  final String userId;
  final String? mediaUrl;
  final String mediaType; // 'image', 'video', 'text'
  final String? caption;
  final String? backgroundColor; // Hex code for text stories
  final DateTime createdAt;
  final DateTime expiresAt;

  // Optional: Joined User Data
  final UserModel? user;

  // Local state for UI
  final bool isViewed;

  const StoryModel({
    required this.id,
    required this.userId,
    this.mediaUrl,
    required this.mediaType,
    this.caption,
    this.backgroundColor,
    required this.createdAt,
    required this.expiresAt,
    this.user,
    this.isViewed = false,
  });

  factory StoryModel.fromJson(Map<String, dynamic> json) {
    return StoryModel(
      id: json['id'],
      userId: json['user_id'],
      mediaUrl: json['media_url'],
      mediaType: json['media_type'] ?? 'image',
      caption: json['caption'],
      backgroundColor: json['background_color'],
      createdAt: DateTime.parse(json['created_at']),
      expiresAt: DateTime.parse(json['expires_at']),
      user: json['user'] != null ? UserModel.fromMap(json['user']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'media_url': mediaUrl,
      'media_type': mediaType,
      'caption': caption,
      'background_color': backgroundColor,
      'created_at': createdAt.toIso8601String(),
      'expires_at': expiresAt.toIso8601String(),
    };
  }
}
