import 'dart:math';

import 'package:flutter/material.dart';

class VanishModeBackground extends StatefulWidget {
  final Widget child;
  final bool isEnabled;

  const VanishModeBackground({
    super.key,
    required this.child,
    this.isEnabled = false,
  });

  @override
  State<VanishModeBackground> createState() => _VanishModeBackgroundState();
}

class _VanishModeBackgroundState extends State<VanishModeBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isEnabled) return widget.child;

    return Stack(
      children: [
        // Dark Background
        Container(color: Colors.black),

        // Smoke/Fog Effect
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return CustomPaint(painter: _SmokePainter(_controller.value));
            },
          ),
        ),

        // Content
        widget.child,
      ],
    );
  }
}

class _SmokePainter extends CustomPainter {
  final double animationValue;
  final List<_SmokeParticle> _particles = [];

  _SmokePainter(this.animationValue) {
    // Generate deterministic particles based on animation value would be hard.
    // Instead, we define a set of particles and move them based on time.
    for (int i = 0; i < 5; i++) {
      _particles.add(_SmokeParticle(i));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60);

    for (final particle in _particles) {
      final progress = (animationValue + particle.offset) % 1.0;

      // Elliptical movement
      final x =
          size.width * 0.5 +
          cos(progress * 2 * pi) * (size.width * 0.3) +
          (particle.xNoise * size.width * 0.1);

      final y =
          size.height * 0.5 +
          sin(progress * 2 * pi) * (size.height * 0.2) +
          (particle.yNoise * size.height * 0.1);

      final radius = size.width * 0.4 + (sin(progress * pi) * 50);

      // Dynamic color (Deep Purple/Blue with higher opacity for visibility)
      final color = Color.lerp(
        Colors.deepPurple.withOpacity(0.3),
        Colors.blueGrey.shade800.withOpacity(0.25),
        (sin(progress * pi) + 1) / 2,
      )!;

      paint.color = color;
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SmokePainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}

class _SmokeParticle {
  final double offset;
  late final double xNoise;
  late final double yNoise;

  _SmokeParticle(int index) : offset = index * 0.2 {
    final r = Random(index);
    xNoise = r.nextDouble() * 2 - 1;
    yNoise = r.nextDouble() * 2 - 1;
  }
}
