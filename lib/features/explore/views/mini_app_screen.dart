// lib/features/explore/views/mini_app_screen.dart

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/explore_models.dart';

class MiniAppScreen extends StatefulWidget {
  final MarketplaceAppModel app;

  const MiniAppScreen({super.key, required this.app});

  @override
  State<MiniAppScreen> createState() => _MiniAppScreenState();
}

class _MiniAppScreenState extends State<MiniAppScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  double _loadProgress = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        "Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/80.0.3987.149 Mobile Safari/537.36",
      )
      ..setBackgroundColor(const Color(0xFF000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (mounted) setState(() => _loadProgress = progress / 100);
          },
          onPageStarted: (String url) {
            if (mounted) {
              setState(() {
                _isLoading = true;
                _loadProgress = 0;
                _errorMessage = null;
              });
            }
          },
          onPageFinished: (String url) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint(
              'Engine Error: ${error.description} (${error.errorCode})',
            );
            if (mounted) {
              setState(() {
                _errorMessage = error.description;
                _isLoading = false;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.app.appUrl ?? ''));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // The Game View
          _errorMessage != null
              ? _buildErrorView(theme)
              : WebViewWidget(controller: _controller),

          // HUD Controls
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 12,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _circularButton(
                  onTap: () => Navigator.pop(context),
                  icon: Icons.close_rounded,
                ),
                _circularButton(
                  onTap: () {
                    _controller.reload();
                  },
                  icon: Icons.refresh_rounded,
                ),
              ],
            ),
          ),

          // Branded Loading Overlay
          if (_isLoading && _errorMessage == null)
            Container(
              color: const Color(0xFF0F172A),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.app.iconUrl != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.network(
                          widget.app.iconUrl!,
                          width: 90,
                          height: 90,
                        ),
                      ),
                    const SizedBox(height: 32),
                    Text(
                      widget.app.name.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 60),
                    SizedBox(
                      width: 160,
                      child: Column(
                        children: [
                          LinearProgressIndicator(
                            value: _loadProgress > 0 ? _loadProgress : null,
                            backgroundColor: Colors.white10,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              theme.primaryColor,
                            ),
                            minHeight: 4,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            "SYNCING ENGINE... ${(_loadProgress * 100).toInt()}%",
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.3),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _circularButton({
    required VoidCallback onTap,
    required IconData icon,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.6),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 10),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }

  Widget _buildErrorView(ThemeData theme) {
    final bool isSSLError =
        (_errorMessage?.toLowerCase().contains("cert") ?? false) ||
        (_errorMessage?.toLowerCase().contains("ssl") ?? false) ||
        (_errorMessage?.toLowerCase().contains("trust") ?? false);

    return Container(
      color: const Color(0xFF0F172A),
      padding: const EdgeInsets.all(40),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSSLError
                  ? Icons.lock_clock_rounded
                  : Icons.error_outline_rounded,
              size: 80,
              color: isSSLError ? Colors.amber : Colors.redAccent,
            ),
            const SizedBox(height: 32),
            Text(
              isSSLError ? "SECURITY SYNC ERROR" : "ENGINE FAILURE",
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? "Unknown connectivity error.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                height: 1.5,
              ),
            ),
            if (isSSLError) ...[
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.withOpacity(0.2)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lightbulb_rounded,
                      color: Colors.amber,
                      size: 20,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "PRO-TIP: Your emulator's clock is out of sync. Please update the Date & Time settings in the emulator to fix this.",
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 60),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                minimumSize: const Size(double.infinity, 64),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: const Text(
                "RETURN TO BASE",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
