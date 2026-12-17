import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../widgets/legal_center_sheet.dart';
import '../../widgets/vynk_components.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _email = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _api = ApiService();
  bool _loading = false;
  bool _success = false;
  String? _error;
  bool _obscure = true;
  bool _acceptedLegal = false;

  Timer? _usernameDebounce;
  bool _checkingUsername = false;
  bool? _usernameAvailable;
  String? _usernameHint;

  @override
  void dispose() {
    _usernameDebounce?.cancel();
    _email.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String raw) {
    _usernameDebounce?.cancel();
    final cleaned = raw.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    if (cleaned.isEmpty) {
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = null;
        _usernameHint = null;
      });
      return;
    }
    if (cleaned.length < 3) {
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = false;
        _usernameHint = 'At least 3 characters';
      });
      return;
    }
    setState(() {
      _checkingUsername = true;
      _usernameHint = 'Checking...';
    });
    _usernameDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final res = await _api.checkUsername(cleaned);
        if (!mounted) return;
        setState(() {
          _checkingUsername = false;
          _usernameAvailable = res.valid && res.available;
          _usernameHint = res.valid
              ? (res.available ? '@${res.username} is available' : (res.reason ?? 'Taken'))
              : (res.reason ?? 'Invalid username');
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _checkingUsername = false;
          _usernameAvailable = null;
          _usernameHint = null;
        });
      }
    });
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final first = _firstName.text.trim();
    final last = _lastName.text.trim();
    final uname = _username.text.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    final pass = _password.text;

    if (email.isEmpty || first.isEmpty || last.isEmpty || uname.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Please fill out all fields');
      return;
    }
    if (uname.length < 3) {
      setState(() => _error = 'Username must be at least 3 characters');
      return;
    }
    if (_usernameAvailable == false) {
      setState(() => _error = _usernameHint ?? 'Please choose an available username');
      return;
    }
    if (!email.contains('@')) {
      setState(() => _error = 'Please enter a valid email');
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters');
      return;
    }
    if (!_acceptedLegal) {
      setState(() => _error = 'Please confirm you are 18+ and accept the Terms & Privacy Policy');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _api.register(
        email: email,
        firstName: first,
        lastName: last,
        username: uname,
        password: pass,
        termsAccepted: true,
        ageConfirmed: true,
      );
      NotificationService.instance.startPolling();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _success = true;
      });
      await Future<void>.delayed(VynkMotion.confirmPause);
      if (mounted) context.go('/onboarding');
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final reduce = VynkMotion.reduceMotion(context);

    Widget logo = const VynkLogo(
      height: 40,
      showTagline: true,
      customTagline: 'PERSONALITY-FIRST CONNECTION',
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
            'Join Vynk',
            style: GoogleFonts.outfit(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: VynkColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Start your journey to deeper chemistry.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: VynkColors.textSecondary,
            ),
          ),
          const SizedBox(height: 22),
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
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _firstName,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.givenName],
                  style: TextStyle(color: VynkColors.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'First name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _lastName,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.familyName],
                  style: TextStyle(color: VynkColors.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Last name',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _username,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: _onUsernameChanged,
            style: TextStyle(color: VynkColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Choose @username (e.g. aaradhya_01)',
              prefixIcon: const Icon(Icons.alternate_email_rounded),
              suffixIcon: _checkingUsername
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : _usernameAvailable == true
                      ? const Icon(Icons.check_circle_rounded,
                          color: VynkColors.success, size: 20)
                      : _usernameAvailable == false
                          ? const Icon(Icons.cancel_rounded,
                              color: VynkColors.nope, size: 20)
                          : null,
            ),
          ),
          if (_usernameHint != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                _usernameHint!,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _usernameAvailable == true
                      ? VynkColors.success
                      : _usernameAvailable == false
                          ? VynkColors.nope
                          : VynkColors.textMuted,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            style: TextStyle(color: VynkColors.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Email address',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            style: TextStyle(color: VynkColors.textPrimary),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Password (min 6 characters)',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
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
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: _acceptedLegal,
                  activeColor: VynkColors.primary,
                  onChanged: (v) => setState(() => _acceptedLegal = v ?? false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                    children: [
                      const TextSpan(
                        text: 'I confirm I am 18+ and agree to the ',
                      ),
                      TextSpan(
                        text: 'Terms of Service',
                        style: const TextStyle(
                          color: VynkColors.primary,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => showLegalCenterSheet(
                                context,
                                initialDocId: 'terms',
                              ),
                      ),
                      const TextSpan(text: ' and '),
                      TextSpan(
                        text: 'Privacy Policy',
                        style: const TextStyle(
                          color: VynkColors.primary,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => showLegalCenterSheet(
                                context,
                                initialDocId: 'privacy',
                              ),
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          VynkButton(
            label: 'Create Account',
            successLabel: 'Account Created',
            onPressed: (_loading || _success) ? null : _submit,
            loading: _loading,
            success: _success,
            icon: Icons.auto_awesome_rounded,
            variant: VynkButtonVariant.primary,
          ),
          const SizedBox(height: 18),
          Center(
            child: TextButton(
              onPressed: () => context.go('/auth/login'),
              child: RichText(
                text: TextSpan(
                  style: GoogleFonts.outfit(
                    color: VynkColors.textMuted,
                    fontSize: 14,
                  ),
                  children: const [
                    TextSpan(text: 'Already have an account? '),
                    TextSpan(
                      text: 'Log in',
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
            left: -80,
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.accent.withValues(alpha: 0.18),
                    VynkColors.accent.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -70,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.primary.withValues(alpha: 0.16),
                    VynkColors.primary.withValues(alpha: 0.04),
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
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      logo,
                      const SizedBox(height: 18),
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
