// lib/features/explore/models/explore_models.dart

class CommunityModel {
  final String id;
  final String name;
  final String? description;
  final String? avatarUrl;
  final String category;
  final int memberCount;
  final bool isVerified;

  CommunityModel({
    required this.id,
    required this.name,
    this.description,
    this.avatarUrl,
    required this.category,
    this.memberCount = 0,
    this.isVerified = false,
  });

  factory CommunityModel.fromJson(Map<String, dynamic> json) {
    return CommunityModel(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      avatarUrl: json['avatar_url'],
      category: json['category'] ?? 'General',
      memberCount: json['member_count'] ?? 0,
      isVerified: json['is_verified'] ?? false,
    );
  }
}

class MarketplaceAppModel {
  final String id;
  final String name;
  final String? description;
  final String? iconUrl;
  final String category;
  final double rating;
  final String developer;
  final String? appUrl;

  MarketplaceAppModel({
    required this.id,
    required this.name,
    this.description,
    this.iconUrl,
    required this.category,
    this.rating = 4.5,
    required this.developer,
    this.appUrl,
  });

  factory MarketplaceAppModel.fromJson(Map<String, dynamic> json) {
    return MarketplaceAppModel(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      iconUrl: json['icon_url'],
      category: json['category'] ?? 'tools',
      rating: (json['rating'] ?? 4.5).toDouble(),
      developer: json['developer'] ?? 'Heylo Team',
      appUrl: json['app_url'],
    );
  }
}

class StickerPackModel {
  final String id;
  final String name;
  final String author;
  final String thumbnailUrl;
  final List<String> stickerUrls;

  StickerPackModel({
    required this.id,
    required this.name,
    required this.author,
    required this.thumbnailUrl,
    required this.stickerUrls,
  });

  factory StickerPackModel.fromJson(Map<String, dynamic> json) {
    return StickerPackModel(
      id: json['id'],
      name: json['name'],
      author: json['author'] ?? 'Anonymous',
      thumbnailUrl: json['thumbnail_url'] ?? '',
      stickerUrls: List<String>.from(json['sticker_urls'] ?? []),
    );
  }
}

class ThemePresetModel {
  final String id;
  final String name;
  final String? primaryColor;
  final String? backgroundColor;
  final String? previewUrl;
  final bool isPremium;

  ThemePresetModel({
    required this.id,
    required this.name,
    this.primaryColor,
    this.backgroundColor,
    this.previewUrl,
    this.isPremium = false,
  });

  factory ThemePresetModel.fromJson(Map<String, dynamic> json) {
    return ThemePresetModel(
      id: json['id'],
      name: json['name'],
      primaryColor: json['primary_color'],
      backgroundColor: json['background_color'],
      previewUrl: json['preview_url'],
      isPremium: json['is_premium'] ?? false,
    );
  }
}
