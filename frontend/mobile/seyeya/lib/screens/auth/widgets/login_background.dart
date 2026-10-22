import 'package:flutter/material.dart';

/// Ken Burns animated background + film-grade vignette gradient.
/// Honors reduce-motion; pauses when [enabled] is false.
class LoginBackground extends StatelessWidget {
  final Animation<double> scale;
  final bool enabled;

  const LoginBackground({
    super.key,
    required this.scale,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/images/rwenzori_bg.jpg',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Image.network(
        'https://images.unsplash.com/photo-1547471080-7cc2caa01a7e?auto=format&fit=crop&w=1200&q=80',
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFF0A120D),
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // Ken Burns drift (or static when disabled)
        if (enabled)
          AnimatedBuilder(
            animation: scale,
            builder: (context, child) => Transform.scale(
              scale: scale.value,
              child: child,
            ),
            child: image,
          )
        else
          image,

        // Film-grade vignette
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.70),
                  Colors.black.withValues(alpha: 0.18),
                  Colors.black.withValues(alpha: 0.35),
                  Colors.black.withValues(alpha: 0.88),
                  Colors.black.withValues(alpha: 0.98),
                ],
                stops: const [0.0, 0.22, 0.52, 0.82, 1.0],
              ),
            ),
          ),
        ),
      ],
    );
  }
}