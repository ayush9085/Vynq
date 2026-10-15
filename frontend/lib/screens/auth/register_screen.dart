import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../../theme.dart';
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
  final _password = TextEditingController();
  final _api = ApiService();
  bool _loading = false;
  String? _error;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final first = _firstName.text.trim();
    final last = _lastName.text.trim();
    final pass = _password.text;

    if (email.isEmpty || first.isEmpty || last.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Please fill out all fields');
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

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _api.register(
        email: email,
        firstName: first,
        lastName: last,
        password: pass,
      );
      if (!mounted) return;
      context.go('/onboarding');
    } catch (e) {
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: Stack(
        children: [
          // Background ambient gradient glows
          Positioned(
            top: -90,
            left: -60,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.accent.withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            right: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.primary.withValues(alpha: 0.20),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
              child: Container(color: Colors.transparent),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      // Official Concept A Brand Logo
                      const VynkLogo(
                        height: 40,
                        showTagline: true,
                        customTagline: 'PERSONALITY-FIRST CONNECTION',
                      )
                          .animate()
                          .fadeIn(duration: 500.ms)
                          .scale(begin: const Offset(0.9, 0.9)),
                      const SizedBox(height: 18),

                      // Glass Card
                      VynkGlassCard(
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

                            if (_error != null)
                              Container(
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
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ).animate().fadeIn().shake(),

                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _firstName,
                                    autofillHints: const [AutofillHints.givenName],
                                    style: const TextStyle(color: VynkColors.textPrimary),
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
                                    autofillHints: const [AutofillHints.familyName],
                                    style: const TextStyle(color: VynkColors.textPrimary),
                                    decoration: const InputDecoration(
                                      hintText: 'Last name',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            TextField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              style: const TextStyle(color: VynkColors.textPrimary),
                              decoration: const InputDecoration(
                                hintText: 'Email address',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),

                            TextField(
                              controller: _password,
                              obscureText: _obscure,
                              autofillHints: const [AutofillHints.newPassword],
                              style: const TextStyle(color: VynkColors.textPrimary),
                              decoration: InputDecoration(
                                hintText: 'Password (min 6 characters)',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(() => _obscure = !_obscure),
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: VynkColors.textMuted,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            VynkButton(
                              label: 'Create Account',
                              onPressed: _loading ? null : _submit,
                              loading: _loading,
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
                      )
                          .animate()
                          .fadeIn(delay: 250.ms, duration: 600.ms)
                          .slideY(begin: 0.1, end: 0),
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
