import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main_navigation.dart';
import 'theme/auth_palette.dart';
import 'widgets/header_capsule.dart';
import 'widgets/center_showcase.dart';
import 'widgets/login_background.dart';
import 'widgets/sign_in_sheet.dart';
import 'widgets/concierge_sheet.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _ambient;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  late final Animation<double> _bgScale;

  bool _reduceMotion = false;
  bool _ambientRunning = false;

  @override
  void initState() {
    super.initState();

    _entrance = AnimationController(
      duration: const Duration(milliseconds: 1100),
      vsync: this,
    );
    _fade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _entrance,
        curve: const Interval(0.0, 0.75, curve: Curves.easeOut),
      ),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entrance,
        curve: const Interval(0.1, 0.95, curve: Curves.easeOutCubic),
      ),
    );

    _ambient = AnimationController(
      duration: const Duration(seconds: 18),
      vsync: this,
    );
    _bgScale = Tween<double>(begin: 1.0, end: 1.07).animate(
      CurvedAnimation(parent: _ambient, curve: Curves.easeInOutSine),
    );

    _entrance.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      _syncAmbient();
    }
  }

  void _syncAmbient() {
    if (_reduceMotion) {
      _ambient.stop();
      _ambient.value = 0.0;
      _ambientRunning = false;
    } else if (!_ambientRunning) {
      _ambient.repeat(reverse: true);
      _ambientRunning = true;
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _ambient.dispose();
    super.dispose();
  }

  void _goToTab(int tab) {
    HapticFeedback.lightImpact();
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => MainNavigation(initialTab: tab),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AuthPalette.ink,
        body: Stack(
          fit: StackFit.expand,
          children: [
            LoginBackground(
              scale: _bgScale,
              enabled: !_reduceMotion,
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 680;
                  return FadeTransition(
                    opacity: _fade,
                    child: SlideTransition(
                      position: _slide,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            HeaderCapsule(
                              onConciergeTap: () =>
                                  ConciergeSheet.show(context),
                            ),
                            //if (!compact) const CenterShowcase(),
                            _buildHeroBlock(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Welcome to\nSeyeya Courts',
          textAlign: TextAlign.center,
          style: AuthType.heroTitle,
        ),
        const SizedBox(height: 6),
        Text(
          'A Place to Call Home.',
          textAlign: TextAlign.center,
          style: AuthType.heroTagline,
        ),
        const SizedBox(height: 30),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: _SignInButton(
            onTap: () => SignInSheet.show(context),
          ),
        ),
        const SizedBox(height: 22),
        _SecondaryLinks(
          onExplore: () => _goToTab(0),
          onBookStay: () => _goToTab(1),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _SignInButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SignInButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Sign in or log in',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          splashColor: AuthPalette.gold.withValues(alpha: 0.25),
          highlightColor: AuthPalette.gold.withValues(alpha: 0.12),
          child: Container(
            height: 54,
            decoration: BoxDecoration(
              color: AuthPalette.inkButton,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: AuthPalette.gold.withValues(alpha: 0.85),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AuthPalette.gold.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('SIGN IN / LOG IN', style: AuthType.signInLabel),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: AuthPalette.gold,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryLinks extends StatelessWidget {
  final VoidCallback onExplore;
  final VoidCallback onBookStay;
  const _SecondaryLinks({
    required this.onExplore,
    required this.onBookStay,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _TextAction(
          icon: Icons.travel_explore_rounded,
          label: 'EXPLORE RESORT',
          onTap: onExplore,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            '•',
            style: TextStyle(
              color: AuthPalette.gold.withValues(alpha: 0.6),
              fontSize: 14,
            ),
          ),
        ),
        _TextAction(
          icon: Icons.calendar_today_outlined,
          label: 'BOOK STAY',
          onTap: onBookStay,
        ),
      ],
    );
  }
}

class _TextAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _TextAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: AuthPalette.gold),
                  const SizedBox(width: 6),
                  Text(label, style: AuthType.secondaryLink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}