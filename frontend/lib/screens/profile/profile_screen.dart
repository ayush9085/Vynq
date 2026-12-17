import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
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
  bool _showMbtiOnCard = true;
  bool _discoveryVisible = true;
  bool _matchAlerts = true;

  // Local optimistic edits applied on top of fetched profile.
  int? _editedAge;
  String? _editedGender;
  List<String>? _editedInterests;
  String? _avatarSeedOverride;

  @override
  void initState() {
    super.initState();
    _future = _api.myProfile();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _verified = prefs.getBool('vynk_verified') ?? false;
        _showMbtiOnCard = prefs.getBool('vynk_pref_show_mbti') ?? true;
        _discoveryVisible = prefs.getBool('vynk_pref_discovery') ?? true;
        _matchAlerts = prefs.getBool('vynk_pref_alerts') ?? true;
        _avatarSeedOverride = prefs.getString('vynk_avatar_seed');
      });
    } catch (_) {}
  }

  Future<void> _setBoolPref(String key, bool val) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, val);
    } catch (_) {}
  }

  void _reloadProfile() {
    setState(() {
      _future = _api.myProfile();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduce = VynkMotion.reduceMotion(context);

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        title: Text(
          'Profile',
          style: GoogleFonts.outfit(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: VynkColors.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: PopupMenuButton<String>(
              tooltip: 'Profile options',
              offset: const Offset(0, 48),
              onSelected: (value) {
                if (value == 'analytics') {
                  context.push('/analytics');
                } else if (value == 'retest') {
                  context.go('/onboarding');
                } else if (value == 'logout') {
                  _logout(context);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'analytics',
                  child: Row(
                    children: [
                      const Icon(Icons.insights_rounded,
                          size: 18, color: VynkColors.accentLight),
                      const SizedBox(width: 10),
                      Text('Personality Insights',
                          style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'retest',
                  child: Row(
                    children: [
                      const Icon(Icons.psychology_outlined,
                          size: 18, color: VynkColors.primary),
                      const SizedBox(width: 10),
                      Text('Retake Assessment',
                          style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary)),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      const Icon(Icons.logout_rounded,
                          size: 18, color: VynkColors.nope),
                      const SizedBox(width: 10),
                      Text(
                        'Log Out',
                        style: GoogleFonts.outfit(
                          color: VynkColors.nope,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: VynkColors.surfaceLight,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: VynkColors.borderSubtle),
                ),
                child: const Icon(
                  Icons.more_vert_rounded,
                  color: VynkColors.textSecondary,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<UserProfile>(
        future: _future,
        builder: (context, snapshot) {
          final Widget bodyChild;
          if (snapshot.connectionState == ConnectionState.waiting) {
            bodyChild = const _ProfileSkeleton(key: ValueKey('profile_skeleton'));
          } else if (snapshot.hasError) {
            bodyChild = Center(
              key: const ValueKey('profile_error'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      color: VynkColors.primary,
                      size: 48,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Could not load your profile',
                      style: GoogleFonts.outfit(
                        color: VynkColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      snapshot.error.toString().replaceAll('Exception: ', ''),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: VynkColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    VynkButton(
                      label: 'Retry',
                      icon: Icons.refresh_rounded,
                      width: 160,
                      height: 48,
                      variant: VynkButtonVariant.secondary,
                      onPressed: _reloadProfile,
                    ),
                  ],
                ),
              ),
            );
          } else {
            final fetched = snapshot.data!;
            final user = UserProfile(
              id: fetched.id,
              firstName: fetched.firstName,
              lastName: fetched.lastName,
              age: _editedAge ?? fetched.age,
              gender: _editedGender ?? fetched.gender,
              interests: _editedInterests ?? fetched.interests,
              mbti: fetched.mbti,
              confidence: fetched.confidence,
            );
            final completion = _completion(user);
            final avatarSeed =
                _avatarSeedOverride ?? '${user.firstName} ${user.lastName}';

            bodyChild = ListView(
              key: const ValueKey('profile_loaded'),
              padding: const EdgeInsets.all(20),
              children: [
                // Profile header
                Center(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: VynkColors.heroGradient,
                          boxShadow: VynkColors.primaryGlow(opacity: 0.28),
                        ),
                        child: CircleAvatar(
                          radius: 54,
                          backgroundColor: VynkColors.surfaceLight,
                          backgroundImage: CachedNetworkImageProvider(
                            VynkImages.profilePortrait(avatarSeed),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${user.firstName} ${user.lastName}',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: VynkColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        button: true,
                        toggled: _verified,
                        label: _verified
                            ? 'Verified member'
                            : 'Tap to verify profile',
                        child: VynkScaleTap(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            final next = !_verified;
                            setState(() => _verified = next);
                            _setBoolPref('vynk_verified', next);
                          },
                          child: AnimatedContainer(
                            duration: VynkMotion.resolve(context, VynkMotion.normal),
                            curve: VynkMotion.easeOut,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _verified
                                  ? VynkColors.success.withValues(alpha: 0.16)
                                  : VynkColors.surfaceLight,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _verified
                                    ? VynkColors.success.withValues(alpha: 0.45)
                                    : VynkColors.borderSubtle,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                VynkMorphIcon(
                                  icon: _verified
                                      ? Icons.verified_rounded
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
                        ),
                      ),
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
                      color: VynkColors.accentLight,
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
                ),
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
                          tween: Tween(
                            begin: reduce ? completion : 0,
                            end: completion,
                          ),
                          duration: VynkMotion.resolve(
                            context,
                            const Duration(milliseconds: 700),
                          ),
                          curve: VynkMotion.easeOut,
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
                ),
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
                ),
                const SizedBox(height: 20),

                // Discovery & Privacy Preferences (with tactile squash toggles)
                VynkGlassCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Discovery Preferences',
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: VynkColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _PreferenceRow(
                        title: 'Show Personality Type',
                        subtitle: 'Display your MBTI badge on Discover cards',
                        value: _showMbtiOnCard,
                        onChanged: (v) {
                          setState(() => _showMbtiOnCard = v);
                          _setBoolPref('vynk_pref_show_mbti', v);
                        },
                      ),
                      const Divider(color: VynkColors.borderSubtle, height: 12),
                      _PreferenceRow(
                        title: 'Active Discovery',
                        subtitle: 'Appear in compatible matches near you',
                        value: _discoveryVisible,
                        onChanged: (v) {
                          setState(() => _discoveryVisible = v);
                          _setBoolPref('vynk_pref_discovery', v);
                        },
                      ),
                      const Divider(color: VynkColors.borderSubtle, height: 12),
                      _PreferenceRow(
                        title: 'Match Alerts',
                        subtitle: 'Highlight new likes and chemistry picks',
                        value: _matchAlerts,
                        onChanged: (v) {
                          setState(() => _matchAlerts = v);
                          _setBoolPref('vynk_pref_alerts', v);
                        },
                      ),
                    ],
                  ),
                ),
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
                VynkScaleTap(
                  semanticLabel: 'Open MBTI Chemistry Calculator',
                  onTap: () => context.push('/calculator'),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: VynkColors.heroGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: VynkColors.primaryGlow(opacity: 0.28),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.bolt_rounded,
                            color: Colors.white, size: 24),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'MBTI Chemistry Calculator',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_ios_rounded,
                            color: Colors.white, size: 14),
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
                        onPressed: () => _openEditProfileSheet(user),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: VynkButton(
                        label: 'Add Photos',
                        icon: Icons.camera_alt_rounded,
                        onPressed: () => _openPhotoStyleSheet(avatarSeed),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
              ],
            );
          }

          return AnimatedSwitcher(
            duration: VynkMotion.resolve(context, VynkMotion.normal),
            switchInCurve: VynkMotion.easeOut,
            switchOutCurve: VynkMotion.easeIn,
            child: bodyChild,
          );
        },
      ),
    );
  }

  Future<void> _openEditProfileSheet(UserProfile user) async {
    final result = await showModalBottomSheet<
        ({int age, String gender, List<String> interests})>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _EditProfileSheet(user: user),
    );
    if (result != null && mounted) {
      setState(() {
        _editedAge = result.age;
        _editedGender = result.gender;
        _editedInterests = result.interests;
      });
    }
  }

  Future<void> _openPhotoStyleSheet(String currentSeed) async {
    final selectedSeed = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => _PhotoPickerSheet(currentSeed: currentSeed),
    );
    if (selectedSeed != null && mounted) {
      setState(() => _avatarSeedOverride = selectedSeed);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('vynk_avatar_seed', selectedSeed);
      } catch (_) {}
    }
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
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: VynkColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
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

  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Log out of Vynk?',
          style: GoogleFonts.outfit(
              color: Colors.white, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'You will need to sign back in to view your matches and chats.',
          style: GoogleFonts.outfit(color: VynkColors.textSecondary),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          Row(
            children: [
              Expanded(
                child: VynkButton(
                  label: 'Cancel',
                  height: 48,
                  variant: VynkButtonVariant.secondary,
                  onPressed: () => Navigator.pop(ctx, false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: VynkButton(
                  label: 'Log Out',
                  height: 48,
                  onPressed: () => Navigator.pop(ctx, true),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _api.logout();
      if (context.mounted) {
        context.go('/auth/login');
      }
    }
  }

  List<(String, String)> _promptEntries(UserProfile user) {
    final first =
        user.interests.isNotEmpty ? user.interests.first : 'new cafes';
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

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Column(
            children: const [
              VynkSkeletonBox(width: 112, height: 112, borderRadius: 56),
              SizedBox(height: 16),
              VynkSkeletonBox(width: 180, height: 28, borderRadius: 10),
              SizedBox(height: 10),
              VynkSkeletonBox(width: 120, height: 32, borderRadius: 16),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: const [
            Expanded(child: VynkSkeletonBox(height: 92, borderRadius: 16)),
            SizedBox(width: 10),
            Expanded(child: VynkSkeletonBox(height: 92, borderRadius: 16)),
            SizedBox(width: 10),
            Expanded(child: VynkSkeletonBox(height: 92, borderRadius: 16)),
          ],
        ),
        const SizedBox(height: 20),
        const VynkSkeletonBox(width: double.infinity, height: 82, borderRadius: 20),
        const SizedBox(height: 20),
        const VynkSkeletonBox(width: double.infinity, height: 160, borderRadius: 20),
      ],
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PreferenceRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          VynkTactileToggle(
            value: value,
            onChanged: onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final UserProfile user;

  const _EditProfileSheet({required this.user});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _ageController;
  late String _gender;
  late List<String> _interests;
  bool _saving = false;
  bool _saved = false;
  String? _error;

  static const _options = [
    'Music',
    'Travel',
    'Coffee',
    'Art',
    'Books',
    'Fitness',
    'Movies',
    'Photography',
    'Nature',
    'Cooking',
  ];

  @override
  void initState() {
    super.initState();
    _ageController = TextEditingController(text: '${widget.user.age ?? 22}');
    _gender = widget.user.gender ?? 'Prefer not to say';
    _interests = List<String>.from(
      widget.user.interests.isNotEmpty
          ? widget.user.interests
          : ['Coffee', 'Music', 'Travel'],
    );
  }

  @override
  void dispose() {
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final age = int.tryParse(_ageController.text.trim());
    if (age == null || age < 18 || age > 100) {
      setState(() => _error = 'Please enter a valid age (18–100).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = true;
    });
    await Future<void>.delayed(VynkMotion.confirmPause);
    if (mounted) {
      Navigator.of(context).pop((
        age: age,
        gender: _gender,
        interests: _interests,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Edit Profile',
                style: GoogleFonts.outfit(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: GoogleFonts.outfit(
                    color: VynkColors.nope,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Age',
                  prefixIcon: Icon(Icons.cake_outlined),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: const [
                  'Male',
                  'Female',
                  'Non-binary',
                  'Other',
                  'Prefer not to say',
                ].contains(_gender)
                    ? _gender
                    : 'Prefer not to say',
                dropdownColor: VynkColors.surface,
                style: const TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Gender Identity',
                  prefixIcon: Icon(Icons.people_outline),
                ),
                items: const [
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                  DropdownMenuItem(value: 'Non-binary', child: Text('Non-binary')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                  DropdownMenuItem(
                    value: 'Prefer not to say',
                    child: Text('Prefer not to say'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _gender = v);
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Interests',
                style: GoogleFonts.outfit(
                  color: VynkColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _options.map((opt) {
                  final selected = _interests.any(
                    (e) => e.toLowerCase() == opt.toLowerCase(),
                  );
                  return VynkScaleTap(
                    onTap: () {
                      setState(() {
                        if (selected) {
                          _interests.removeWhere(
                            (e) => e.toLowerCase() == opt.toLowerCase(),
                          );
                        } else {
                          _interests.add(opt.toLowerCase());
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: VynkMotion.resolve(context, VynkMotion.fast),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? VynkColors.primary.withValues(alpha: 0.2)
                            : VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected
                              ? VynkColors.primary
                              : VynkColors.borderSubtle,
                        ),
                      ),
                      child: Text(
                        opt,
                        style: GoogleFonts.outfit(
                          color: selected
                              ? Colors.white
                              : VynkColors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              VynkButton(
                label: 'Save Changes',
                successLabel: 'Profile Saved',
                loading: _saving,
                success: _saved,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoPickerSheet extends StatefulWidget {
  final String currentSeed;

  const _PhotoPickerSheet({required this.currentSeed});

  @override
  State<_PhotoPickerSheet> createState() => _PhotoPickerSheetState();
}

class _PhotoPickerSheetState extends State<_PhotoPickerSheet> {
  late String _selected;
  bool _uploading = false;
  bool _done = false;

  static const _seeds = [
    'vynk_classic',
    'vynk_sunny',
    'vynk_midnight',
    'vynk_studio',
    'vynk_aura',
    'vynk_spark',
  ];

  @override
  void initState() {
    super.initState();
    _selected = widget.currentSeed;
  }

  Future<void> _apply() async {
    setState(() => _uploading = true);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _done = true;
    });
    await Future<void>.delayed(VynkMotion.confirmPause);
    if (mounted) Navigator.of(context).pop(_selected);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Choose Profile Portrait',
              style: GoogleFonts.outfit(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: VynkColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pick a fresh look for your Discover card.',
              style: GoogleFonts.outfit(
                color: VynkColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _seeds.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (ctx, i) {
                final seed = _seeds[i];
                final active = _selected == seed;
                return VynkScaleTap(
                  onTap: () => setState(() => _selected = seed),
                  child: AnimatedContainer(
                    duration: VynkMotion.resolve(context, VynkMotion.fast),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: active ? VynkColors.heroGradient : null,
                      border: active
                          ? null
                          : Border.all(color: VynkColors.borderSubtle),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: CachedNetworkImage(
                        imageUrl: VynkImages.profilePortrait(seed),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 22),
            VynkButton(
              label: 'Apply Portrait',
              successLabel: 'Updated',
              loading: _uploading,
              success: _done,
              onPressed: _apply,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 11,
                color: VynkColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
