import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../widgets/vynk_components.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _api = ApiService();
  bool _loading = false;
  bool _success = false;
  String? _error;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final emailText = _email.text.trim();
    final passText = _password.text;

    if (emailText.isEmpty || passText.isEmpty) {
      setState(() => _error = 'Please enter your email or @username and password');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _api.login(email: emailText, password: passText);
      NotificationService.instance.startPolling();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _success = true;
      });
      await Future<void>.delayed(VynkMotion.confirmPause);
      if (mounted) context.go('/home');
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  void _showSocialComingSoon(String provider) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$provider sign-in is coming soon — please sign in with email.',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduce = VynkMotion.reduceMotion(context);

    Widget logo = const VynkLogo(
      height: 40,
      showTagline: true,
      customTagline: 'SWIPE LESS. CONNECT DEEPER.',
    );
    if (!reduce) {
      logo = logo
          .animate()
          .fadeIn(duration: VynkMotion.slow, curve: VynkMotion.easeOut)
          .scale(begin: const Offset(0.94, 0.94), curve: VynkMotion.easeOut);
    }

    Widget card = VynkGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      borderRadius: 26,
      opacity: 0.08,
      borderColor: Colors.white.withValues(alpha: 0.14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome back',
            style: GoogleFonts.outfit(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: VynkColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Find someone who just gets you.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: VynkColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: VynkMotion.resolve(context, VynkMotion.fast),
            switchInCurve: VynkMotion.easeOut,
            switchOutCurve: VynkMotion.easeIn,
            child: _error != null
                ? Semantics(
                    liveRegion: true,
                    child: Container(
                      key: ValueKey(_error),
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 18),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VynkColors.nope.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: VynkColors.nope.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: VynkColors.nope,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _error!,
                              style: GoogleFonts.outfit(
                                color: VynkColors.nope,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            style: const TextStyle(color: VynkColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Email or @username',
              prefixIcon: Icon(
                Icons.alternate_email_rounded,
                color: VynkColors.textMuted.withValues(alpha: 0.8),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            style: const TextStyle(color: VynkColors.textPrimary),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Password',
              prefixIcon: Icon(
                Icons.lock_outline_rounded,
                color: VynkColors.textMuted.withValues(alpha: 0.8),
              ),
              suffixIcon: Semantics(
                button: true,
                label: _obscure ? 'Show password' : 'Hide password',
                child: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: VynkMorphIcon(
                    icon: _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: VynkColors.textMuted,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),
          VynkButton(
            label: 'Enter Vynk',
            successLabel: 'Signed In',
            onPressed: (_loading || _success) ? null : _submit,
            loading: _loading,
            success: _success,
            icon: Icons.arrow_forward_rounded,
            variant: VynkButtonVariant.primary,
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'OR',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: VynkColors.textMuted,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _SocialIconBtn(
                  icon: Icons.g_mobiledata_rounded,
                  label: 'Google',
                  onTap: () => _showSocialComingSoon('Google'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SocialIconBtn(
                  icon: Icons.apple_rounded,
                  label: 'Apple',
                  onTap: () => _showSocialComingSoon('Apple'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () => context.go('/auth/register'),
              child: RichText(
                text: TextSpan(
                  style: GoogleFonts.outfit(
                    color: VynkColors.textMuted,
                    fontSize: 14,
                  ),
                  children: const [
                    TextSpan(text: 'New to Vynk? '),
                    TextSpan(
                      text: 'Create an account',
                      style: TextStyle(
                        color: VynkColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!reduce) {
      card = card
          .animate()
          .fadeIn(delay: 140.ms, duration: VynkMotion.slow, curve: VynkMotion.easeOut)
          .slideY(begin: 0.05, end: 0, curve: VynkMotion.easeOut);
    }

    return Scaffold(
      backgroundColor: VynkColors.background,
      body: Stack(
        children: [
          Positioned(
            top: -110,
            right: -80,
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.primary.withValues(alpha: 0.18),
                    VynkColors.primary.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -70,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.accent.withValues(alpha: 0.16),
                    VynkColors.accent.withValues(alpha: 0.04),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      logo,
                      const SizedBox(height: 20),
                      card,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SocialIconBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SocialIconBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return VynkScaleTap(
      semanticLabel: 'Continue with $label',
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E2E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
            width: 1.2,
          ),
          boxShadow: VynkColors.surfaceShadow(
            opacity: 0.28,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(width: 8),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
