// File: lib/features/stories/views/widgets/story_circle.dart

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heylo/core/widgets/avatar_image.dart';

import '../../models/story_model.dart';

class StoryCircle extends StatelessWidget {
  final List<StoryModel> stories;
  final VoidCallback onTap;
  final bool isMe;

  const StoryCircle({
    super.key,
    required this.stories,
    required this.onTap,
    this.isMe = false,
  });

  @override
  Widget build(BuildContext context) {
    if (stories.isEmpty && !isMe) return const SizedBox.shrink();

    final avatarUrl = stories.isNotEmpty ? stories.first.user?.avatarUrl : null;
    final userName = stories.isNotEmpty
        ? (stories.first.user?.name ?? 'User')
        : 'Me';

    final hasStories = stories.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Custom Border for Stories
                if (hasStories)
                  CustomPaint(
                    size: const Size(68, 68),
                    painter: _StoryBorderPainter(
                      color: Theme.of(context).primaryColor,
                      stories: stories,
                    ),
                  ),

                // Outer circle for 'Me' if no stories
                if (!hasStories && isMe)
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.grey.withOpacity(0.3),
                        width: 1.5,
                      ),
                    ),
                  ),

                // Avatar
                AvatarImage(
                  url: avatarUrl,
                  radius: 28, // Resulting circle is 56px wide
                  fallbackName: userName,
                ),

                // Add button for 'Me'
                if (isMe)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isMe ? "My Status" : (userName.split(' ')[0]),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _StoryBorderPainter extends CustomPainter {
  final Color color;
  final List<StoryModel> stories;

  _StoryBorderPainter({required this.color, required this.stories});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final double radius = size.width / 2;
    final int count = stories.length;
    final double spacing = count > 1 ? 6.0 : 0.0;
    final double arcLength = (2 * pi - (spacing * count * pi / 180)) / count;

    // Viewed Paint (Grey)
    final viewedPaint = Paint()
      ..color = Colors.grey.withOpacity(0.5)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < count; i++) {
      final double startAngle = -pi / 2 + i * (arcLength + spacing * pi / 180);

      // Check if this segment corresponds to a viewed story
      final isViewed = stories[i].isViewed;

      canvas.drawArc(
        Rect.fromCircle(center: Offset(radius, radius), radius: radius - 2),
        startAngle + (spacing * pi / 360),
        arcLength,
        false,
        isViewed ? viewedPaint : paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
