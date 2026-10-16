import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/api_models.dart';
import '../../services/api_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiService();
  late Future<UserProfile> _future;
  bool _verified = false;

  @override
  void initState() {
    super.initState();
    _future = _api.myProfile();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        title: Text(
          'Profile',
          style: GoogleFonts.outfit(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: VynkColors.textPrimary,
          ),
        ),
        actions: [
          GestureDetector(
            onTap: () => _showMenuPopup(context),
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: VynkColors.surfaceLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VynkColors.borderSubtle),
              ),
              child: const Icon(
                Icons.more_vert,
                color: VynkColors.textSecondary,
                size: 20,
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<UserProfile>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: VynkColors.primary),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                snapshot.error.toString(),
                style: GoogleFonts.outfit(color: VynkColors.textMuted),
              ),
            );
          }

          final user = snapshot.data!;
          final completion = _completion(user);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Profile header
              Center(
                child: Column(
                  children: [
                    // Photo with gradient ring
                    Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: VynkColors.heroGradient,
                            boxShadow: VynkColors.primaryGlow(opacity: 0.3),
                          ),
                          child: CircleAvatar(
                            radius: 54,
                            backgroundColor: VynkColors.surfaceLight,
                            backgroundImage: CachedNetworkImageProvider(
                              VynkImages.profilePortrait(
                                '${user.firstName} ${user.lastName}',
                              ),
                            ),
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 500.ms)
                        .scale(begin: const Offset(0.85, 0.85)),
                    const SizedBox(height: 16),
                    Text(
                      '${user.firstName} ${user.lastName}',
                      style: GoogleFonts.outfit(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: VynkColors.textPrimary,
                      ),
                    ).animate().fadeIn(delay: 200.ms),
                    const SizedBox(height: 8),
                    // Verified badge
                    GestureDetector(
                      onTap: () => setState(() => _verified = !_verified),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _verified
                              ? VynkColors.success.withValues(alpha: 0.15)
                              : VynkColors.surfaceLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _verified
                                ? VynkColors.success.withValues(alpha: 0.4)
                                : VynkColors.borderSubtle,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _verified
                                  ? Icons.verified
                                  : Icons.verified_outlined,
                              color: _verified
                                  ? VynkColors.success
                                  : VynkColors.textMuted,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _verified ? 'Verified Member' : 'Verify Profile',
                              style: GoogleFonts.outfit(
                                color: _verified
                                    ? VynkColors.success
                                    : VynkColors.textMuted,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(delay: 300.ms),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Stats row
              Row(
                children: [
                  _StatCard(
                    label: 'Personality',
                    value: user.mbti ?? 'ENFP',
                    icon: Icons.psychology_rounded,
                    color: VynkColors.accent,
                    isMbti: true,
                  ),
                  const SizedBox(width: 10),
                  _StatCard(
                    label: 'Confidence',
                    value: user.confidence != null
                        ? '${(user.confidence! * 100).toStringAsFixed(0)}%'
                        : '85%',
                    icon: Icons.insights_rounded,
                    color: VynkColors.primary,
                  ),
                  const SizedBox(width: 10),
                  _StatCard(
                    label: 'Age',
                    value: '${user.age ?? 22}',
                    icon: Icons.cake_rounded,
                    color: VynkColors.superLike,
                  ),
                ],
              ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1, end: 0),
              const SizedBox(height: 20),

              // Profile completion
              VynkGlassCard(
                padding: const EdgeInsets.all(18),
                borderRadius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Profile Completion',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w700,
                            color: VynkColors.textPrimary,
                          ),
                        ),
                        ShaderMask(
                          shaderCallback: (bounds) =>
                              VynkColors.heroGradient.createShader(bounds),
                          child: Text(
                            '${(completion * 100).toStringAsFixed(0)}%',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: completion),
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOut,
                        builder: (context, value, _) {
                          return LinearProgressIndicator(
                            value: value,
                            minHeight: 6,
                            backgroundColor: VynkColors.surfaceLight,
                            valueColor: const AlwaysStoppedAnimation(
                              VynkColors.primary,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 400.ms),
              const SizedBox(height: 20),

              // Bio section
              VynkGlassCard(
                padding: const EdgeInsets.all(18),
                borderRadius: 20,
                borderColor: VynkColors.primary.withValues(alpha: 0.2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bio Snapshot',
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: VynkColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _bioRow('Gender', user.gender ?? 'Not specified'),
                    const SizedBox(height: 14),
                    Text(
                      'Passions & Interests',
                      style: GoogleFonts.outfit(
                        color: VynkColors.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (user.interests.isNotEmpty
                              ? user.interests
                              : ['Coffee', 'Design', 'Music', 'Travel', 'Art'])
                          .map((e) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: VynkColors.surfaceLight,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: VynkColors.borderSubtle,
                            ),
                          ),
                          child: Text(
                            e,
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 500.ms),
              const SizedBox(height: 20),

              // Profile prompts
              Text(
                'Profile Prompts',
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ..._promptEntries(user).map(
                (entry) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: VynkColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: VynkColors.borderSubtle,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.$1,
                        style: GoogleFonts.outfit(
                          color: VynkColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        entry.$2,
                        style: GoogleFonts.outfit(
                          color: VynkColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // MBTI Chemistry Calculator Banner
              GestureDetector(
                onTap: () => context.push('/calculator'),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: VynkColors.heroGradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: VynkColors.primaryGlow(opacity: 0.3),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.bolt_rounded, color: Colors.white, size: 24),
                      const SizedBox(width: 10),
                      Text(
                        'MBTI Chemistry Calculator',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 14),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: VynkButton(
                      label: 'Edit Profile',
                      variant: VynkButtonVariant.outline,
                      icon: Icons.edit_rounded,
                      onPressed: () {},
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: VynkButton(
                      label: 'Add Photos',
                      icon: Icons.camera_alt_rounded,
                      onPressed: () {},
                    ),
                  ),
                ],
              ).animate().fadeIn(delay: 600.ms),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  Widget _bioRow(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            color: VynkColors.textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  double _completion(UserProfile user) {
    var filled = 0;
    const total = 6;
    if (user.firstName.trim().isNotEmpty) filled++;
    if ((user.age ?? 0) > 0) filled++;
    if ((user.gender ?? '').trim().isNotEmpty) filled++;
    if (user.interests.isNotEmpty) filled++;
    if ((user.mbti ?? '').trim().isNotEmpty) filled++;
    if (user.confidence != null) filled++;
    return (filled / total).clamp(0, 1).toDouble();
  }

  void _showMenuPopup(BuildContext context) {
    showMenu<String>(
      context: context,
      position: const RelativeRect.fromLTRB(300, 60, 16, 0),
      items: [
        PopupMenuItem(
          child: Row(
            children: [
              const Icon(Icons.logout, size: 18, color: Colors.red),
              const SizedBox(width: 10),
              Text('Logout', style: GoogleFonts.outfit(color: Colors.red, fontWeight: FontWeight.w600)),
            ],
          ),
          onTap: () => _logout(context),
        ),
      ],
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VynkColors.surface,
        title: Text(
          'Logout?',
          style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: GoogleFonts.outfit(color: VynkColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.outfit(color: VynkColors.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Logout', style: GoogleFonts.outfit(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      if (context.mounted) {
        context.go('/auth/login');
      }
    }
  }

  List<(String, String)> _promptEntries(UserProfile user) {
    final first = user.interests.isNotEmpty
        ? user.interests.first
        : 'new cafes';
    final second = user.interests.length > 1
        ? user.interests[1]
        : 'deep conversations';

    return [
      (
        '💕 My ideal first date',
        'A relaxed plan with $first and good conversation.',
      ),
      (
        '✨ I will instantly vibe with',
        'Someone kind, playful, and curious about $second.',
      ),
      (
        '🌙 Current life mood',
        'Building a meaningful connection, one honest chat at a time.',
      ),
    ];
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isMbti;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.isMbti = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: VynkColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.outfit(fontSize: 11, color: VynkColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
