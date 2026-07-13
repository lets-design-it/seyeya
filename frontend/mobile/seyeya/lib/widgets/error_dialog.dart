import 'package:flutter/material.dart';
import '../theme/hotel_theme.dart';
import 'glass_widgets.dart';

class ErrorDialog extends StatefulWidget {
  final String title;
  final String message;

  const ErrorDialog({
    super.key,
    required this.title,
    required this.message,
  });

  static Future<void> show(BuildContext context, String message, {String title = "Error"}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => ErrorDialog(title: title, message: message),
    );
  }

  @override
  State<ErrorDialog> createState() => _ErrorDialogState();
}

class _ErrorDialogState extends State<ErrorDialog> with TickerProviderStateMixin {
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _scaleAnimation = CurvedAnimation(
      parent: _scaleController,
      curve: Curves.elasticOut,
    );

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    _scaleController.forward().then((_) {
      _fadeController.forward();
    });
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: GlassCard(
        blur: 25.0,
        radius: 24.0,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Animated Warning Icon
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: HotelTheme.accentOrange.withOpacity(0.15),
                    border: Border.all(
                      color: HotelTheme.accentOrange.withOpacity(0.4),
                      width: 2.0,
                    ),
                  ),
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: 38,
                    color: HotelTheme.accentOrange,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              
              // Error Title
              Text(
                widget.title.toUpperCase(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: HotelTheme.accentOrange,
                      letterSpacing: 1.2,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              
              // Error Message
              FadeTransition(
                opacity: _fadeAnimation,
                child: Text(
                  widget.message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: HotelTheme.textPrimary,
                        height: 1.4,
                      ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 28),
              
              // Dismiss Button
              GoldButton(
                height: 48,
                onTap: () {
                  Navigator.of(context).pop(); // Close dialog
                },
                child: const Text("OKAY"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
