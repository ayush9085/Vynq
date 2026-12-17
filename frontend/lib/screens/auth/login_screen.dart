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
    Theme.of(context);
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
            style: TextStyle(color: VynkColors.textPrimary),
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
            style: TextStyle(color: VynkColors.textPrimary),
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
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _loading ? null : _openForgotPasswordSheet,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Forgot password?',
                style: GoogleFonts.outfit(
                  color: VynkColors.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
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

  Future<void> _openForgotPasswordSheet() async {
    final idCtrl = TextEditingController(text: _email.text.trim());
    final codeCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool codeSent = false;
    bool busy = false;
    String? sheetError;
    String? infoMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              18,
              22,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  codeSent ? 'Enter Recovery Code' : 'Reset Password',
                  style: GoogleFonts.outfit(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: VynkColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  codeSent
                      ? 'Enter the 6-digit recovery code and choose a new password.'
                      : 'Enter your account email or @username to receive a 6-digit reset code.',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: VynkColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: idCtrl,
                  enabled: !codeSent && !busy,
                  style: TextStyle(color: VynkColors.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Email or @username',
                    prefixIcon: Icon(Icons.alternate_email_rounded, size: 19),
                  ),
                ),
                if (codeSent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: codeCtrl,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: VynkColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: '6-digit code',
                      prefixIcon: Icon(Icons.pin_rounded, size: 19),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    style: TextStyle(color: VynkColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'New password (min 6 chars)',
                      prefixIcon: Icon(Icons.lock_reset_rounded, size: 19),
                    ),
                  ),
                ],
                if (infoMsg != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: VynkColors.success.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: VynkColors.success.withValues(alpha: 0.38),
                      ),
                    ),
                    child: Text(
                      infoMsg!,
                      style: GoogleFonts.outfit(
                        color: VynkColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (sheetError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    sheetError!,
                    style: GoogleFonts.outfit(
                      color: VynkColors.nope,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final ident = idCtrl.text.trim();
                          if (ident.isEmpty) {
                            setSheetState(
                              () => sheetError = 'Enter your email or @username.',
                            );
                            return;
                          }
                          setSheetState(() {
                            busy = true;
                            sheetError = null;
                          });
                          try {
                            if (!codeSent) {
                              final devCode = await _api.forgotPassword(ident);
                              if (devCode != null && devCode.isNotEmpty) {
                                codeCtrl.text = devCode;
                              }
                              setSheetState(() {
                                codeSent = true;
                                busy = false;
                                infoMsg = devCode != null
                                    ? 'Recovery code generated: $devCode (valid 15 min).'
                                    : 'Recovery code issued if the account exists.';
                              });
                            } else {
                              if (codeCtrl.text.trim().length < 4 ||
                                  passCtrl.text.length < 6) {
                                setSheetState(() {
                                  busy = false;
                                  sheetError =
                                      'Enter the 6-digit code and a password of 6+ characters.';
                                });
                                return;
                              }
                              await _api.resetPassword(
                                emailOrUsername: ident,
                                code: codeCtrl.text.trim(),
                                newPassword: passCtrl.text,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (mounted) {
                                _email.text = ident;
                                _password.text = passCtrl.text;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Password updated! You can sign in now.',
                                    ),
                                  ),
                                );
                              }
                            }
                          } catch (e) {
                            setSheetState(() {
                              busy = false;
                              sheetError =
                                  e.toString().replaceFirst('Exception: ', '');
                            });
                          }
                        },
                  child: Text(
                    busy
                        ? 'Please wait...'
                        : (codeSent ? 'Reset Password' : 'Send Recovery Code'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    idCtrl.dispose();
    codeCtrl.dispose();
    passCtrl.dispose();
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
          color: VynkColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: VynkColors.borderSubtle,
            width: 1.2,
          ),
          boxShadow: VynkColors.surfaceShadow(
            opacity: 0.14,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: VynkColors.textPrimary, size: 22),
            const SizedBox(width: 8),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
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
