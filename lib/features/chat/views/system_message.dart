import 'package:flutter/material.dart';

class SystemMessage extends StatelessWidget {
  final String text;
  final String? actionText;
  final VoidCallback? onTap;

  const SystemMessage({
    super.key,
    required this.text,
    this.actionText,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 8),
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E), // Dark grey/black bubble
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB0B0B0), // Grey text
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (actionText != null && onTap != null) ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: onTap,
                    child: Text(
                      actionText!,
                      style: TextStyle(
                        color: Theme.of(context).primaryColor, // Blue-ish
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
