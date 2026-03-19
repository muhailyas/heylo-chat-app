import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heylo/core/widgets/system_ui_handler.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/view_model/notifiers/auth_notifier.dart';
import '../view_models/notifiers/story_notifier.dart';

class CreateStoryScreen extends ConsumerStatefulWidget {
  const CreateStoryScreen({super.key});

  @override
  ConsumerState<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends ConsumerState<CreateStoryScreen> {
  final _captionController = TextEditingController();
  final _textStoryController = TextEditingController();

  // State
  File? _selectedMedia;
  String _mediaType = 'image';
  bool _isLoading = false;
  bool _isTextMode = false; // "Type" mode vs "Media" mode

  // Text Mode Options
  final List<Color> _bgColors = [
    const Color(0xFF8E24AA), // Purple
    const Color(0xFF00695C), // Teal
    const Color(0xFFC62828), // Red
    const Color(0xFF1565C0), // Blue
    const Color(0xFF263238), // Black/Grey
    const Color(0xFFD84315), // Orange
  ];
  int _colorIndex = 0;

  // Fonts
  final List<TextStyle> _fonts = [
    const TextStyle(
      fontFamily: 'Roboto',
      fontWeight: FontWeight.bold,
    ), // Classic
    const TextStyle(
      fontFamily: 'Courier',
      fontWeight: FontWeight.bold,
    ), // Typewriter
    const TextStyle(
      fontFamily: 'serif',
      fontStyle: FontStyle.italic,
      fontWeight: FontWeight.bold,
    ), // Elegant
    const TextStyle(
      fontWeight: FontWeight.w900,
      letterSpacing: 2,
    ), // Impact-like
  ];
  int _fontIndex = 0;

  // Filters
  final List<ColorFilter?> _filters = [
    null, // No Filter
    const ColorFilter.matrix([
      1.3,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.3,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.3,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ]), // High Saturation
    const ColorFilter.matrix([
      0.2126,
      0.7152,
      0.0722,
      0.0,
      0.0,
      0.2126,
      0.7152,
      0.0722,
      0.0,
      0.0,
      0.2126,
      0.7152,
      0.0722,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ]), // Greyscale
    const ColorFilter.matrix([
      0.393,
      0.769,
      0.189,
      0.0,
      0.0,
      0.349,
      0.686,
      0.168,
      0.0,
      0.0,
      0.272,
      0.534,
      0.131,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ]), // Sepia
    const ColorFilter.matrix([
      0.8,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      0.8,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      0.8,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ]), // Dimmed
  ];
  int _filterIndex = 0;

  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _captionController.dispose();
    _textStoryController.dispose();
    super.dispose();
  }

  Future<void> _pickMedia(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(source: source);
      if (picked != null) {
        setState(() {
          _selectedMedia = File(picked.path);
          _mediaType = 'image';
          _isTextMode = false;
        });
      }
    } catch (e) {
      debugPrint("Error picking media: $e");
    }
  }

  Future<void> _postStory() async {
    debugPrint(
      '[CreateStoryScreen] _postStory called. IsTextMode: $_isTextMode',
    );

    // Validation
    if (_isTextMode) {
      if (_textStoryController.text.trim().isEmpty) {
        debugPrint('[CreateStoryScreen] Validation failed: Text empty');
        return;
      }
    } else {
      if (_selectedMedia == null) {
        debugPrint('[CreateStoryScreen] Validation failed: Media null');
        return;
      }
    }

    setState(() => _isLoading = true);

    try {
      final notifier = ref.read(storyProvider.notifier);

      final userId = ref.read(authProvider).userId;

      if (userId == null) {
        debugPrint(
          '[CreateStoryScreen] Error: No userId found in authProvider',
        );
        throw Exception('User not logged in');
      }

      if (_isTextMode) {
        // Post Text Story
        // We treat it as 'text' mediaType with NO file, but with backgroundColor
        final hexColor =
            '#${_bgColors[_colorIndex].value.toRadixString(16).substring(2)}';

        // Note: We are just sending text content.
        // To persist Font choice, we'd need a 'metadata' field or inline HTML etc.
        // For now, we only persist content & color. Font is client-side ephemeral in this MVP unless we add a column.
        // We'll stick to just sending content for now.
        debugPrint(
          '[CreateStoryScreen] Posting text story. Details: $hexColor, content-len: ${_textStoryController.text.length}',
        );

        await notifier.createStory(
          userId: userId,
          mediaType: 'text',
          caption: _textStoryController.text.trim(),
          backgroundColor: hexColor,
        );
      } else {
        debugPrint(
          '[CreateStoryScreen] Posting media story. Type: $_mediaType, File: ${_selectedMedia?.path}',
        );

        await notifier.createStory(
          userId: userId,
          mediaType: _mediaType,
          mediaFile: _selectedMedia,
          caption: _captionController.text.trim().isEmpty
              ? null
              : _captionController.text.trim(),
        );
      }

      debugPrint('[CreateStoryScreen] Story posted successfully');

      if (mounted) Navigator.pop(context);
    } catch (e, stack) {
      debugPrint('[CreateStoryScreen] Error posting story: $e\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to post story: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleColor() {
    setState(() {
      _colorIndex = (_colorIndex + 1) % _bgColors.length;
    });
  }

  void _toggleFont() {
    setState(() {
      _fontIndex = (_fontIndex + 1) % _fonts.length;
    });
  }

  void _toggleFilter() {
    setState(() {
      _filterIndex = (_filterIndex + 1) % _filters.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _isTextMode ? _bgColors[_colorIndex] : Colors.black;

    return SystemUIHandler(
      scaffoldBackgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isTextMode) ...[
            IconButton(
              onPressed: _toggleFont,
              icon: const Icon(Icons.text_fields_rounded, color: Colors.white),
              tooltip: "Change Font",
            ),
            IconButton(
              onPressed: _toggleColor,
              icon: const Icon(Icons.palette_outlined, color: Colors.white),
              tooltip: "Change Color",
            ),
          ] else if (_selectedMedia != null) ...[
            IconButton(
              onPressed: _toggleFilter,
              icon: const Icon(
                Icons.filter_vintage_outlined,
                color: Colors.white,
              ),
              tooltip: "Apply Filter",
            ),
          ],

          // Post Button (Top Right text button style)
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: _isLoading
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  )
                : TextButton(
                    onPressed: _postStory,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: const Text(
                      "Post",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
          ),
        ],
      ),

      // Use extendBodyBehindAppBar logic implicitly by checking our Layout
      // Ideally SystemUIHandler wraps Scaffold.
      // But here we need the body to fill screen.
      // Let's restructure: stack for content -> controls overlay.
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            // 1. Content Layer
            Positioned.fill(
              child: _isTextMode ? _buildTextModeUI() : _buildMediaModeUI(),
            ),

            // 2. Bottom Controls (Mode Switcher)
            if (!_isLoading)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.only(bottom: 30, top: 20),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.transparent, Colors.black87],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildModeBtn("Type", Icons.text_fields_rounded, () {
                        setState(() => _isTextMode = true);
                      }, isActive: _isTextMode),
                      const SizedBox(width: 24),
                      _buildModeBtn(
                        "Camera",
                        Icons.camera_alt_rounded,
                        () {
                          _pickMedia(ImageSource.camera);
                        },
                        isActive: !_isTextMode && _selectedMedia == null,
                      ), // Highlight if we want default
                      const SizedBox(width: 24),
                      _buildModeBtn(
                        "Gallery",
                        Icons.photo_library_rounded,
                        () {
                          _pickMedia(ImageSource.gallery);
                        },
                        isActive: !_isTextMode && _selectedMedia != null,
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

  Widget _buildTextModeUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: TextField(
          controller: _textStoryController,
          autofocus: true,
          textAlign: TextAlign.center,
          style: _fonts[_fontIndex].copyWith(
            color: Colors.white,
            fontSize: 40,
            shadows: [
              const Shadow(
                offset: Offset(0, 2),
                blurRadius: 4,
                color: Colors.black26,
              ),
            ],
          ),
          maxLines: null,
          cursorColor: Colors.white,
          decoration: const InputDecoration(
            hintText: "Type a status",
            hintStyle: TextStyle(color: Colors.white54, fontSize: 40),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }

  Widget _buildMediaModeUI() {
    if (_selectedMedia == null) {
      // Placeholder / Default state before picking
      // We can auto-launch camera or show a "Pick" prompt
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.perm_media_outlined, size: 80, color: Colors.white38),
            SizedBox(height: 16),
            Text(
              "Select a photo to share",
              style: TextStyle(color: Colors.white54),
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter:
              _filters[_filterIndex] ??
              const ColorFilter.mode(Colors.transparent, BlendMode.dst),
          child: Image.file(_selectedMedia!, fit: BoxFit.contain),
        ),
        // Overlay Caption Input
        Positioned(
          bottom: 100, // Above control bar
          left: 0,
          right: 0,
          child: Container(
            color: Colors.black45,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _captionController,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              decoration: const InputDecoration(
                hintText: "Add a caption...",
                hintStyle: TextStyle(color: Colors.white60),
                border: InputBorder.none,
                icon: Icon(Icons.short_text, color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModeBtn(
    String label,
    IconData icon,
    VoidCallback onTap, {
    required bool isActive,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isActive ? Colors.white : Colors.white24,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isActive ? Colors.black : Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.white : Colors.white60,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
