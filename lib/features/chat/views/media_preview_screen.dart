import 'dart:io';

import 'package:flutter/material.dart';

class MediaPreviewScreen extends StatefulWidget {
  final File file;
  final bool isImage;
  final bool allowViewOnce;

  const MediaPreviewScreen({
    super.key,
    required this.file,
    required this.isImage,
    this.allowViewOnce = true,
  });

  @override
  State<MediaPreviewScreen> createState() => _MediaPreviewScreenState();
}

class _MediaPreviewScreenState extends State<MediaPreviewScreen> {
  bool isViewOnce = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Content
            Center(
              child: Builder(
                builder: (context) {
                  final ext = widget.file.path.split('.').last.toLowerCase();
                  final isImageFile =
                      widget.isImage ||
                      ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext);

                  if (isImageFile) {
                    return Image.file(
                      widget.file,
                      fit: BoxFit.contain,
                      width: double.infinity,
                    );
                  }

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.insert_drive_file_rounded,
                        size: 100,
                        color: Colors.white54,
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          widget.file.path.split('/').last,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // Top Bar
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Spacer(),
                    // Tools like crop/rotate could go here
                  ],
                ),
              ),
            ),

            // Bottom Bar
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black.withOpacity(0.8), Colors.transparent],
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Caption Field with View Once Toggle
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.only(left: 16, right: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F2C34),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: TextField(
                                style: TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  hintText: 'Add a caption...',
                                  hintStyle: TextStyle(color: Colors.white54),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                maxLines: 5,
                                minLines: 1,
                              ),
                            ),
                            if (widget.isImage && widget.allowViewOnce)
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    isViewOnce = !isViewOnce;
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isViewOnce
                                            ? 'Photo set to View Once'
                                            : 'Photo set to Standard',
                                      ),
                                      duration: const Duration(
                                        milliseconds: 800,
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isViewOnce
                                        ? Theme.of(
                                            context,
                                          ).colorScheme.primary.withOpacity(0.2)
                                        : Colors.transparent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isViewOnce
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.primary
                                          : Colors.white38,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '1',
                                      style: TextStyle(
                                        color: isViewOnce
                                            ? Theme.of(
                                                context,
                                              ).colorScheme.primary
                                            : Colors.white70,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Send Button
                    Container(
                      margin: const EdgeInsets.only(bottom: 2),
                      width: 48,
                      height: 48,
                      child: FloatingActionButton(
                        onPressed: () {
                          Navigator.pop(context, {
                            'send': true,
                            'isViewOnce': isViewOnce,
                          });
                        },
                        elevation: 0,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        shape: const CircleBorder(),
                        heroTag: 'send_media_btn',
                        child: const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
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
}
