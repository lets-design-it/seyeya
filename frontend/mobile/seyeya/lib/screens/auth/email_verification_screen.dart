import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/error_dialog.dart';
import '../../state/app_state.dart';
import '../main_navigation.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String fullName;
  final String email;
  final String phoneNumber;
  final String password;

  const EmailVerificationScreen({
    super.key,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.password,
  });

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen>
    with TickerProviderStateMixin {
  late final List<TextEditingController> _digitControllers;
  late final List<FocusNode> _digitFocusNodes;

  int _resendCountdown = 60;
  Timer? _countdownTimer;
  bool _isVerifying = false;
  bool _isResending = false;
  bool _isSuccess = false;
  String? _errorMessage;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _digitControllers = List.generate(4, (_) => TextEditingController());
    _digitFocusNodes = List.generate(4, (_) => FocusNode());

    // Pulsing animation for the luxury icon badge
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Shake animation for error state
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -12.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -12.0, end: 12.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 12.0, end: -8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeOut));

    _startCountdown();

    // Auto-focus first digit field after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _digitFocusNodes.isNotEmpty) {
        _digitFocusNodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pulseController.dispose();
    _shakeController.dispose();
    for (final c in _digitControllers) {
      c.dispose();
    }
    for (final f in _digitFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(() => _resendCountdown = 60);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        timer.cancel();
      }
    });
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return "$m:$s";
  }

  void _onDigitChanged(int index, String value) {
    setState(() {
      _errorMessage = null;
    });

    // Handle paste of 4 digits into any box
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isNotEmpty) {
        for (int i = 0; i < 4; i++) {
          if (i < digits.length) {
            _digitControllers[i].text = digits[i];
          }
        }
        if (digits.length >= 4) {
          _digitFocusNodes[3].unfocus();
          _handleVerify();
          return;
        } else {
          _digitFocusNodes[digits.length.clamp(0, 3)].requestFocus();
        }
      }
      return;
    }

    if (value.isNotEmpty) {
      if (index < 3) {
        _digitFocusNodes[index + 1].requestFocus();
      } else {
        _digitFocusNodes[index].unfocus();
        // Check if all 4 are filled
        final code = _digitControllers.map((c) => c.text).join();
        if (code.length == 4) {
          _handleVerify();
        }
      }
    }
  }

  void _handleBackspace(int index) {
    if (_digitControllers[index].text.isEmpty && index > 0) {
      _digitControllers[index - 1].clear();
      _digitFocusNodes[index - 1].requestFocus();
    }
  }

  void _handleResend() async {
    if (_resendCountdown > 0 || _isResending || _isVerifying) return;

    setState(() {
      _isResending = true;
      _errorMessage = null;
    });
    HapticFeedback.lightImpact();

    try {
      final state = AppStateProvider.of(context);
      await state.requestEmailVerification(widget.email);

      if (mounted) {
        setState(() {
          _isResending = false;
        });
        _startCountdown();

        // Clear boxes & refocus box 0
        for (final c in _digitControllers) {
          c.clear();
        }
        _digitFocusNodes[0].requestFocus();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: LuxuryTheme.surface,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: LuxuryTheme.primaryGold.withValues(alpha: 0.4)),
            ),
            content: Row(
              children: [
                const Icon(Icons.mark_email_read_rounded, color: LuxuryTheme.primaryGold, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "A fresh verification code was sent to ${widget.email}",
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isResending = false);
        ErrorDialog.show(
          context,
          e.toString().replaceAll('Exception: ', ''),
          title: "Resend Failed",
        );
      }
    }
  }

  void _handleVerify() async {
    final code = _digitControllers.map((c) => c.text.trim()).join();
    if (code.length < 4) {
      setState(() {
        _errorMessage = "Please enter all 4 digits of the verification code.";
      });
      _shakeController.forward(from: 0.0);
      HapticFeedback.vibrate();
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });
    HapticFeedback.mediumImpact();

    try {
      final state = AppStateProvider.of(context);

      // Step 1: Verify 4-digit code against backend
      final verificationToken = await state.verifyEmailCode(widget.email, code);

      // Step 2: Proceed with account registration
      await state.register(
        widget.fullName,
        widget.email,
        widget.phoneNumber,
        widget.password,
        verificationToken: verificationToken,
      );

      if (mounted) {
        setState(() {
          _isVerifying = false;
          _isSuccess = true;
        });
        HapticFeedback.heavyImpact();

        // Brief delay to celebrate success state before smooth transition
        await Future.delayed(const Duration(milliseconds: 700));

        if (mounted) {
          await Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const MainNavigation()),
            (route) => false,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
        _shakeController.forward(from: 0.0);
        HapticFeedback.vibrate();

        // Clear input to allow fresh attempt
        for (final c in _digitControllers) {
          c.clear();
        }
        _digitFocusNodes[0].requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      body: Stack(
        children: [
          // Background atmospheric glows
          Positioned(
            top: -100,
            left: -80,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    LuxuryTheme.primaryGold.withValues(alpha: 0.18),
                    LuxuryTheme.primaryGold.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            right: -60,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF1E3A8A).withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top App Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.hotel_class_rounded,
                            color: LuxuryTheme.primaryGold.withValues(alpha: 0.9),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "SEYEYA COURTS",
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 44), // Symmetry spacer
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 16),

                        // Glowing Luxury Badge Icon
                        ScaleTransition(
                          scale: _pulseAnimation,
                          child: Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  LuxuryTheme.primaryGold.withValues(alpha: 0.25),
                                  Colors.white.withValues(alpha: 0.04),
                                ],
                              ),
                              border: Border.all(
                                color: LuxuryTheme.primaryGold.withValues(alpha: 0.6),
                                width: 1.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: LuxuryTheme.primaryGold.withValues(alpha: 0.2),
                                  blurRadius: 24,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Center(
                              child: _isSuccess
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: LuxuryTheme.primaryGold,
                                      size: 46,
                                    )
                                  : const Icon(
                                      Icons.mark_email_read_outlined,
                                      color: LuxuryTheme.primaryGold,
                                      size: 42,
                                    ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Heading
                        const Text(
                          "Verify Your Email",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 10),

                        Text(
                          "We've dispatched a 4-digit verification code to confirm your email address.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Email Pill Chip with Edit action
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: LuxuryTheme.primaryGold.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.mail_outline_rounded,
                                color: LuxuryTheme.primaryGold,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.email,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => Navigator.of(context).pop(),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.edit_rounded,
                                    color: LuxuryTheme.primaryGold,
                                    size: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 36),

                        // Animated 4-digit OTP Container
                        AnimatedBuilder(
                          animation: _shakeAnimation,
                          builder: (context, child) {
                            return Transform.translate(
                              offset: Offset(_shakeAnimation.value, 0),
                              child: child,
                            );
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: BackdropFilter(
                              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 28,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: _errorMessage != null
                                        ? Colors.redAccent.withValues(alpha: 0.6)
                                        : Colors.white.withValues(alpha: 0.12),
                                    width: 1.2,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: List.generate(4, (index) {
                                        return _buildDigitBox(index);
                                      }),
                                    ),

                                    if (_errorMessage != null) ...[
                                      const SizedBox(height: 18),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.error_outline_rounded,
                                            color: Colors.redAccent,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              _errorMessage!,
                                              style: const TextStyle(
                                                color: Colors.redAccent,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Resend Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "Didn't receive the code? ",
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 13,
                              ),
                            ),
                            if (_resendCountdown > 0)
                              Row(
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    color: LuxuryTheme.primaryGold.withValues(alpha: 0.8),
                                    size: 15,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    "Resend in ${_formatCountdown(_resendCountdown)}",
                                    style: TextStyle(
                                      color: LuxuryTheme.primaryGold.withValues(alpha: 0.9),
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              )
                            else
                              GestureDetector(
                                onTap: _handleResend,
                                child: _isResending
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation(LuxuryTheme.primaryGold),
                                        ),
                                      )
                                    : const Text(
                                        "Resend Code",
                                        style: TextStyle(
                                          color: LuxuryTheme.primaryGold,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          decoration: TextDecoration.underline,
                                          decorationColor: LuxuryTheme.primaryGold,
                                        ),
                                      ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 36),

                        // Action Button
                        _buildVerifyButton(),

                        const SizedBox(height: 20),

                        // Return to registration link
                        TextButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).pop();
                          },
                          child: Text(
                            "Edit Registration Details",
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDigitBox(int index) {
    final controller = _digitControllers[index];
    final focusNode = _digitFocusNodes[index];
    final isFocused = focusNode.hasFocus;
    final isFilled = controller.text.isNotEmpty;

    return Focus(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace) {
          _handleBackspace(index);
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        width: 62,
        height: 68,
        decoration: BoxDecoration(
          color: isFocused
              ? LuxuryTheme.primaryGold.withValues(alpha: 0.12)
              : (isFilled ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _errorMessage != null
                ? Colors.redAccent.withValues(alpha: 0.7)
                : (isFocused
                    ? LuxuryTheme.primaryGold
                    : (isFilled
                        ? LuxuryTheme.primaryGold.withValues(alpha: 0.5)
                        : Colors.white.withValues(alpha: 0.15))),
            width: isFocused ? 2.0 : 1.4,
          ),
          boxShadow: isFocused
              ? [
                  BoxShadow(
                    color: LuxuryTheme.primaryGold.withValues(alpha: 0.25),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Center(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 1,
            style: const TextStyle(
              color: LuxuryTheme.primaryGold,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            ),
            decoration: const InputDecoration(
              counterText: "",
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            onChanged: (val) => _onDigitChanged(index, val),
          ),
        ),
      ),
    );
  }

  Widget _buildVerifyButton() {
    return GestureDetector(
      onTap: _isVerifying || _isSuccess ? null : _handleVerify,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          gradient: _isSuccess
              ? const LinearGradient(
                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                )
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [LuxuryTheme.primaryGold, Color(0xFF8B5E3C)],
                ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: (_isSuccess ? const Color(0xFF10B981) : LuxuryTheme.primaryGold).withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: _isVerifying
              ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                    SizedBox(width: 14),
                    Text(
                      "Verifying Security Code...",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                )
              : _isSuccess
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 10),
                        Text(
                          "Verified! Opening SEYEYA Courts...",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Verify & Complete Registration",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.4,
                          ),
                        ),
                        SizedBox(width: 10),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}
