import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../state/app_state.dart';
import '../../../widgets/error_dialog.dart';
import '../../main_navigation.dart';
import '../email_verification_screen.dart';
import '../theme/auth_palette.dart';
import 'loading_overlay.dart';
import 'luxury_text_field.dart';
import 'social_login_button.dart';

enum AuthMode { signIn, register, forgot }
enum ForgotStep { form, sent }

class SignInSheet extends StatefulWidget {
  final AuthMode initialMode;
  final bool navigateHomeOnSuccess;
  final VoidCallback? onSuccess;

  const SignInSheet({
    super.key,
    this.initialMode = AuthMode.signIn,
    this.navigateHomeOnSuccess = true,
    this.onSuccess,
  });

  static Future<bool?> show(
    BuildContext context, {
    AuthMode mode = AuthMode.signIn,
    bool navigateHomeOnSuccess = true,
    VoidCallback? onSuccess,
  }) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      useSafeArea: true,
      builder: (_) => SignInSheet(
        initialMode: mode,
        navigateHomeOnSuccess: navigateHomeOnSuccess,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends State<SignInSheet> {
  late AuthMode _mode;
  bool _busy = false;
  String _busyMessage = 'Preparing your experience…';

  // ---- Sign-in ----
  final _signInKey = GlobalKey<FormState>();
  final _signInEmail = TextEditingController();
  final _signInPassword = TextEditingController();
  bool _signInObscure = true;

  // ---- Register ----
  final _registerKey = GlobalKey<FormState>();
  final _regName = TextEditingController();
  final _regEmail = TextEditingController();
  final _regPhone = TextEditingController();
  final _regPassword = TextEditingController();
  final _regConfirm = TextEditingController();
  bool _regObscure = true;
  bool _regConfirmObscure = true;
  int _regStep = 0;
  String _passwordStrength = '';
  Color _strengthColor = Colors.transparent;

  // ---- Forgot ----
  final _forgotKey = GlobalKey<FormState>();
  final _forgotEmail = TextEditingController();
  ForgotStep _forgotStep = ForgotStep.form;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _regPassword.addListener(_updateStrength);
  }

  @override
  void dispose() {
    _signInEmail.dispose();
    _signInPassword.dispose();
    _regName.dispose();
    _regEmail.dispose();
    _regPhone.dispose();
    _regPassword.removeListener(_updateStrength);
    _regPassword.dispose();
    _regConfirm.dispose();
    _forgotEmail.dispose();
    super.dispose();
  }

  // ---------------- shared ----------------

  String _clean(Object e) =>
      e.toString().replaceAll('Exception: ', '').trim();

  void _setBusy(bool value, [String? message]) {
    if (!mounted) return;
    setState(() {
      _busy = value;
      if (message != null) _busyMessage = message;
    });
  }

  void _switchMode(AuthMode next) {
    if (_busy || _mode == next) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = next;
      _regStep = 0;
      _forgotStep = ForgotStep.form;
    });
  }

  void _closeAndGoHome() {
    widget.onSuccess?.call();
    if (!widget.navigateHomeOnSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    final root = Navigator.of(context, rootNavigator: true);
    Navigator.of(context).pop(true);
    root.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainNavigation()),
      (_) => false,
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------- sign-in ----------------

  Future<void> _submitSignIn() async {
    if (_busy || !_signInKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _setBusy(true, 'Welcoming you to Seyeya…');
    try {
      final state = AppStateProvider.of(context);
      await state.login(_signInEmail.text.trim(), _signInPassword.text);
      if (!mounted) return;
      _closeAndGoHome();
    } catch (e) {
      if (!mounted) return;
      _setBusy(false);
      ErrorDialog.show(context, _clean(e), title: 'Sign In Failed');
    }
  }

  Future<void> _submitSocialSignIn(String provider) async {
    if (_busy) return;
    if (!kDebugMode) {
      ErrorDialog.show(
        context,
        'Social sign-in is not yet available. Please use email.',
        title: 'Coming Soon',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    _setBusy(true, 'Connecting with $provider…');
    try {
      final state = AppStateProvider.of(context);
      await state.login('alexandra.sterling@royalgrand.com', 'password');
      if (!mounted) return;
      _closeAndGoHome();
    } catch (e) {
      if (!mounted) return;
      _setBusy(false);
      ErrorDialog.show(context, _clean(e), title: 'Social Login Failed');
    }
  }

  // ---------------- register ----------------

  void _updateStrength() {
    final password = _regPassword.text;
    if (password.isEmpty) {
      if (_passwordStrength.isNotEmpty) {
        setState(() {
          _passwordStrength = '';
          _strengthColor = Colors.transparent;
        });
      }
      return;
    }
    double score = 0;
    if (password.length >= 6) score += 0.25;
    if (password.length >= 10) score += 0.25;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 0.25;
    if (RegExp(r'[0-9]').hasMatch(password)) score += 0.25;
    if (RegExp(r'[!@#\$&*~]').hasMatch(password)) score += 0.25;
    score = score.clamp(0.0, 1.0);
    late final String text;
    late final Color color;
    if (score <= 0.25) {
      text = 'Weak';
      color = AuthPalette.danger;
    } else if (score <= 0.75) {
      text = 'Medium';
      color = AuthPalette.gold;
    } else {
      text = 'Strong';
      color = AuthPalette.success;
    }
    setState(() {
      _passwordStrength = text;
      _strengthColor = color;
    });
  }

  void _registerContinue() {
    if (_regName.text.trim().split(' ').length < 2) {
      _snack('Please enter first and last name');
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
        .hasMatch(_regEmail.text.trim())) {
      _snack('Please enter a valid email address');
      return;
    }
    setState(() => _regStep = 1);
  }

  Future<void> _submitRegister() async {
    if (_busy) return;
    if (!RegExp(r'^\+?[0-9\s\-()]{8,15}$').hasMatch(_regPhone.text.trim())) {
      _snack('Please enter a valid phone number');
      return;
    }
    if (_regPassword.text.length < 6) {
      _snack('Password must be at least 6 characters');
      return;
    }
    if (_regConfirm.text != _regPassword.text) {
      _snack('Passwords do not match');
      return;
    }
    FocusScope.of(context).unfocus();
    _setBusy(true, 'Sending verification code…');
    try {
      final state = AppStateProvider.of(context);
      final email = _regEmail.text.trim();
      await state.requestEmailVerification(email);
      if (!mounted) return;
      _setBusy(false);
      final root = Navigator.of(context, rootNavigator: true);
      Navigator.of(context).pop();
      root.push(
        MaterialPageRoute(
          builder: (_) => EmailVerificationScreen(
            fullName: _regName.text.trim(),
            email: email,
            phoneNumber: _regPhone.text.trim(),
            password: _regPassword.text,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _setBusy(false);
      ErrorDialog.show(
        context,
        _clean(e),
        title: 'Verification Request Failed',
      );
    }
  }

  Future<void> _submitSocialRegister(String provider) async {
    if (_busy) return;
    if (!kDebugMode) {
      ErrorDialog.show(
        context,
        'Social sign-up is not yet available. Please use email.',
        title: 'Coming Soon',
      );
      return;
    }
    _setBusy(true, 'Continuing with $provider…');
    try {
      final state = AppStateProvider.of(context);
      await state.register(
        'Social User',
        'social@royalgrand.com',
        '+1 (555) 019-9999',
        'password',
      );
      if (!mounted) return;
      _closeAndGoHome();
    } catch (e) {
      if (!mounted) return;
      _setBusy(false);
      ErrorDialog.show(context, _clean(e), title: 'Social Signup Failed');
    }
  }

  // ---------------- forgot ----------------

  Future<void> _submitForgot() async {
    if (_busy || !_forgotKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _setBusy(true, 'Sending reset link…');
    try {
      final state = AppStateProvider.of(context);
      final email = _forgotEmail.text.trim();

      // Adjust the method name to whatever AppState exposes.
      // If AppState has no reset method yet, drop the `await` below and
      // keep the Future.delayed for now, but keep _busy around it.
      await state.requestPasswordReset(email);
      // await Future<void>.delayed(const Duration(milliseconds: 1500)); // temp

      if (!mounted) return;
      _setBusy(false);
      setState(() => _forgotStep = ForgotStep.sent);
    } catch (e) {
      if (!mounted) return;
      _setBusy(false);
      ErrorDialog.show(
        context,
        _clean(e),
        title: 'Reset Request Failed',
      );
    }
  }

  void _backToForgotForm() {
    if (_busy) return;
    setState(() {
      _forgotStep = ForgotStep.form;
      _forgotEmail.clear();
    });
  }

  // ---------------- build ----------------

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.92,
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                top: 16,
                left: 24,
                right: 24,
              ),
              decoration: BoxDecoration(
                color: AuthPalette.inkSheet,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border.all(
                  color: AuthPalette.gold.withValues(alpha: 0.35),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.65),
                    blurRadius: 40,
                    offset: const Offset(0, -10),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildGrabHandle(),
                      const SizedBox(height: 16),
                      _buildHeader(),
                      const SizedBox(height: 20),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          final slide = Tween<Offset>(
                            begin: const Offset(0, 0.04),
                            end: Offset.zero,
                          ).animate(animation);
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: slide,
                              child: child,
                            ),
                          );
                        },
                        child: switch (_mode) {
                          AuthMode.signIn => _buildSignInForm(
                              key: const ValueKey('signIn'),
                            ),
                          AuthMode.register => _buildRegisterForm(
                              key: const ValueKey('register'),
                            ),
                          AuthMode.forgot => _buildForgotForm(
                              key: const ValueKey('forgot'),
                            ),
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_busy) LoadingOverlay(message: _busyMessage),
      ],
    );
  }

  Widget _buildGrabHandle() => Center(
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: AuthPalette.gold.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      );

  Widget _buildHeader() {
    final title = switch (_mode) {
      AuthMode.signIn => 'Guest & Resident Portal',
      AuthMode.register => 'Create Your Account',
      AuthMode.forgot => 'Reset Your Password',
    };
    final subtitle = switch (_mode) {
      AuthMode.signIn =>
        'Enter credentials to view bookings & itinerary',
      AuthMode.register => 'Join Seyeya Courts in a few quick steps',
      AuthMode.forgot =>
        'We\'ll email you a link to reset your password',
    };
    return Row(
      children: [
        Container(
          width: 3.5,
          height: 22,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: AuthPalette.gold,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AuthType.sheetTitle),
              Text(subtitle, style: AuthType.sheetSubtitle),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Close',
          icon: Icon(
            Icons.close_rounded,
            color: Colors.white.withValues(alpha: 0.55),
            size: 20,
          ),
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  // ---------------- sign-in ----------------

  Widget _buildSignInForm({Key? key}) {
    return Form(
      key: _signInKey,
      child: Column(
        key: key,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LuxuryTextField(
            controller: _signInEmail,
            label: 'EMAIL ADDRESS',
            hint: 'e.g. guest@seyeyacourts.com',
            prefixIcon: Icons.email_outlined,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Please enter your email';
              }
              if (!v.contains('@')) return 'Please enter a valid email address';
              return null;
            },
          ),
          const SizedBox(height: 14),
          LuxuryTextField(
            controller: _signInPassword,
            label: 'PASSWORD',
            hint: 'Enter your account password',
            prefixIcon: Icons.lock_outline_rounded,
            isPassword: true,
            obscureText: _signInObscure,
            onToggleVisibility: () =>
                setState(() => _signInObscure = !_signInObscure),
            textInputAction: TextInputAction.done,
            keyboardType: TextInputType.visiblePassword,
            onFieldSubmitted: (_) => _submitSignIn(),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Please enter your password';
              return null;
            },
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed:
                  _busy ? null : () => _switchMode(AuthMode.forgot),
              style: TextButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text('Forgot Password?',
                  style: AuthType.sheetFieldLink),
            ),
          ),
          const SizedBox(height: 14),
          _primaryButton(
            label: 'SIGN IN',
            onPressed: _busy ? null : _submitSignIn,
          ),
          const SizedBox(height: 18),
          _divider('OR CONTINUE WITH'),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SocialLoginButton(
                label: 'G',
                isText: true,
                semanticLabel: 'Sign in with Google',
                onTap: () => _submitSocialSignIn('Google'),
              ),
              const SizedBox(width: 18),
              SocialLoginButton(
                icon: Icons.apple_rounded,
                semanticLabel: 'Sign in with Apple',
                onTap: () => _submitSocialSignIn('Apple'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _switchModeFooter(
            prompt: "Don't have an account? ",
            action: 'CREATE ACCOUNT',
            onTap: () => _switchMode(AuthMode.register),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  // ---------------- register ----------------

  Widget _buildRegisterForm({Key? key}) {
    final isStepOne = _regStep == 0;
    return Form(
      key: _registerKey,
      child: Column(
        key: key,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _stepDots(),
          const SizedBox(height: 20),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: isStepOne ? _regStepOne() : _regStepTwo(),
          ),
          const SizedBox(height: 20),
          _divider('OR SIGN UP WITH'),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SocialLoginButton(
                label: 'G',
                isText: true,
                semanticLabel: 'Sign up with Google',
                onTap: () => _submitSocialRegister('Google'),
              ),
              const SizedBox(width: 18),
              SocialLoginButton(
                icon: Icons.apple_rounded,
                semanticLabel: 'Sign up with Apple',
                onTap: () => _submitSocialRegister('Apple'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _switchModeFooter(
            prompt: 'Already have an account? ',
            action: 'SIGN IN',
            onTap: () => _switchMode(AuthMode.signIn),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _regStepOne() => Column(
        key: const ValueKey('regStep1'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LuxuryTextField(
            controller: _regName,
            label: 'FULL NAME',
            hint: 'Enter first and last name',
            prefixIcon: Icons.person_outline_rounded,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.name,
          ),
          const SizedBox(height: 14),
          LuxuryTextField(
            controller: _regEmail,
            label: 'EMAIL ADDRESS',
            hint: 'Enter email address',
            prefixIcon: Icons.email_outlined,
            textInputAction: TextInputAction.done,
            keyboardType: TextInputType.emailAddress,
            onFieldSubmitted: (_) => _registerContinue(),
          ),
          const SizedBox(height: 26),
          _primaryButton(label: 'CONTINUE', onPressed: _registerContinue),
        ],
      );

  Widget _regStepTwo() => Column(
        key: const ValueKey('regStep2'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LuxuryTextField(
            controller: _regPhone,
            label: 'PHONE NUMBER',
            hint: 'Enter phone number',
            prefixIcon: Icons.phone_outlined,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 14),
          LuxuryTextField(
            controller: _regPassword,
            label: 'PASSWORD',
            hint: 'At least 6 characters',
            prefixIcon: Icons.lock_outline_rounded,
            isPassword: true,
            obscureText: _regObscure,
            onToggleVisibility: () =>
                setState(() => _regObscure = !_regObscure),
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.visiblePassword,
          ),
          if (_passwordStrength.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _strengthColor,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$_passwordStrength password',
                  style: TextStyle(
                    color: _strengthColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          LuxuryTextField(
            controller: _regConfirm,
            label: 'CONFIRM PASSWORD',
            hint: 'Re-enter password',
            prefixIcon: Icons.lock_outline_rounded,
            isPassword: true,
            obscureText: _regConfirmObscure,
            onToggleVisibility: () =>
                setState(() => _regConfirmObscure = !_regConfirmObscure),
            textInputAction: TextInputAction.done,
            keyboardType: TextInputType.visiblePassword,
            onFieldSubmitted: (_) => _submitRegister(),
          ),
          const SizedBox(height: 12),
          Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.mark_email_unread_outlined,
                  color: AuthPalette.gold.withValues(alpha: 0.8),
                  size: 13,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'A 4-digit code will be sent to verify your email',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _busy ? null : () => setState(() => _regStep = 0),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Back',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _primaryButton(
                  label: 'REGISTER',
                  onPressed: _busy ? null : _submitRegister,
                ),
              ),
            ],
          ),
        ],
      );

  Widget _stepDots() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _dot(active: _regStep == 0),
          const SizedBox(width: 8),
          _dot(active: _regStep == 1),
        ],
      );

  Widget _dot({required bool active}) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: active ? 20 : 8,
        height: 8,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          color: active ? AuthPalette.gold : Colors.white24,
        ),
      );

  // ---------------- forgot ----------------

  Widget _buildForgotForm({Key? key}) {
    return Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: _forgotStep == ForgotStep.form
              ? _forgotFormBody()
              : _forgotSentBody(),
        ),
        const SizedBox(height: 20),
        _switchModeFooter(
          prompt: _forgotStep == ForgotStep.form
              ? 'Remember your password? '
              : 'Check your inbox, then ',
          action: 'SIGN IN',
          onTap: () => _switchMode(AuthMode.signIn),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _forgotFormBody() {
    return Form(
      key: _forgotKey,
      child: Column(
        key: const ValueKey('forgotForm'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LuxuryTextField(
            controller: _forgotEmail,
            label: 'EMAIL ADDRESS',
            hint: 'Enter your account email',
            prefixIcon: Icons.email_outlined,
            textInputAction: TextInputAction.done,
            keyboardType: TextInputType.emailAddress,
            onFieldSubmitted: (_) => _submitForgot(),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Please enter your email';
              }
              if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
                  .hasMatch(v.trim())) {
                return 'Please enter a valid email address';
              }
              return null;
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Enter the email associated with your account '
            'and we will send a password reset link.',
            style: AuthType.sheetSubtitle.copyWith(height: 1.5),
          ),
          const SizedBox(height: 22),
          _primaryButton(
            label: 'SEND RESET LINK',
            onPressed: _busy ? null : _submitForgot,
          ),
        ],
      ),
    );
  }

  Widget _forgotSentBody() {
    return Column(
      key: const ValueKey('forgotSent'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AuthPalette.gold.withValues(alpha: 0.10),
              border: Border.all(
                color: AuthPalette.gold.withValues(alpha: 0.35),
              ),
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              color: AuthPalette.gold,
              size: 42,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Check Your Email',
          textAlign: TextAlign.center,
          style: AuthType.sheetTitle.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 10),
        Text(
          'We sent a reset link to '
          '${_forgotEmail.text.trim().isEmpty ? "your email" : _forgotEmail.text.trim()}.',
          textAlign: TextAlign.center,
          style: AuthType.sheetSubtitle.copyWith(height: 1.5),
        ),
        const SizedBox(height: 24),
        _primaryButton(
          label: 'BACK TO SIGN IN',
          onPressed: _busy ? null : () => _switchMode(AuthMode.signIn),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : _backToForgotForm,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'Use a different email',
            style: AuthType.sheetFieldLink,
          ),
        ),
      ],
    );
  }

  // ---------------- shared widgets ----------------

  Widget _primaryButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AuthPalette.gold,
          foregroundColor: AuthPalette.inkSoft,
          disabledBackgroundColor: AuthPalette.gold.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: AuthType.signInLabel.copyWith(
                color: AuthPalette.inkSoft,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_rounded, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _divider(String label) => Row(
        children: [
          Expanded(child: Divider(color: AuthPalette.hairline)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(label, style: AuthType.sheetDivider),
          ),
          Expanded(child: Divider(color: AuthPalette.hairline)),
        ],
      );

  Widget _switchModeFooter({
    required String prompt,
    required String action,
    required VoidCallback onTap,
  }) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(prompt, style: AuthType.sheetBody),
        TextButton(
          onPressed: _busy ? null : onTap,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            action,
            style: AuthType.sheetFieldLink.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}