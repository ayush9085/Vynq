import 'dart:async';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/device_security_service.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../theme_controller.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/anthem_card.dart';
import '../../widgets/legal_center_sheet.dart';
import '../../widgets/vynk_components.dart';
import '../../widgets/vynk_photo_gallery.dart';
import '../../widgets/vynk_qr.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiService();
  late Future<UserProfile> _future;

  bool _verified = false;
  bool _matchAlerts = true;
  bool _quietHours = false;
  bool _verifying = false;
  bool _detectingLocation = false;
  int _activeTab = 0; // 0 = My Profile, 1 = Settings

  // Local optimistic edits applied on top of fetched profile.
  UserProfile? _editedProfile;
  String? _photoVersionOverride;
  List<String>? _photosOverride;
  bool _photoRemoved = false;
  String? _avatarSeedOverride;

  String? _prefGenderOverride;
  RangeValues? _prefAgeRangeOverride;
  double? _maxDistanceOverride;
  String? _locationTagOverride;
  double? _latitudeOverride;
  double? _longitudeOverride;
  bool? _prefOnlyRealPhotosOverride;
  bool? _blindModeOverride;
  bool? _isPausedOverride;
  bool? _verifiedOverride;
  bool? _allowVoiceCallsOverride;
  bool? _allowVideoCallsOverride;
  bool? _showOnlineOverride;
  bool? _readReceiptsOverride;
  bool? _showMbtiOverride;
  String? _voiceBioOverride;
  bool _voiceBioRemoved = false;
  List<String>? _hiddenUsernamesOverride;
  List<Map<String, String>>? _promptsOverride;
  bool _bioExpanded = false;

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
        _matchAlerts = prefs.getBool('vynk_pref_alerts') ?? true;
        _quietHours = prefs.getBool('vynk_pref_quiet_hours') ?? false;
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
    if (TickerMode.valuesOf(context).enabled) {
      Theme.of(context);
    }

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        title: Text(
          _activeTab == 0 ? 'Profile' : 'Settings',
          style: GoogleFonts.outfit(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: VynkColors.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: _activeTab == 0 ? 'Open Settings' : 'Back to Profile',
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _activeTab = _activeTab == 0 ? 1 : 0);
            },
            icon: Icon(
              _activeTab == 0 ? Icons.settings_outlined : Icons.person_outline_rounded,
              color: VynkColors.textPrimary,
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: VynkThemeController.instance.isDarkNotifier,
            builder: (context, isDark, _) => IconButton(
              tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
              onPressed: () {
                HapticFeedback.lightImpact();
                VynkThemeController.instance.toggle();
              },
              icon: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                color: VynkColors.textPrimary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: PopupMenuButton<String>(
              tooltip: 'Profile options',
              offset: const Offset(0, 48),
              onSelected: (value) {
                if (value == 'analytics') {
                  context.push('/analytics');
                } else if (value == 'retest') {
                  context.push('/onboarding');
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
                child: Icon(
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
            final fetched = _editedProfile ?? snapshot.data!;
            final effectivePhotos = _photoRemoved
                ? const <String>[]
                : (_photosOverride ?? fetched.photos);
            final effectivePhotoVersion = _photoRemoved
                ? null
                : (_photoVersionOverride ??
                    fetched.photoVersion ??
                    (effectivePhotos.isNotEmpty ? effectivePhotos.first : null));
            final user = UserProfile(
              id: fetched.id,
              firstName: fetched.firstName,
              lastName: fetched.lastName,
              username: fetched.username,
              age: fetched.age,
              gender: fetched.gender,
              bio: fetched.bio,
              interests: fetched.interests,
              mbti: fetched.mbti,
              confidence: fetched.confidence,
              photoVersion: effectivePhotoVersion,
              photos: effectivePhotos,
              preferredGender:
                  _prefGenderOverride ?? fetched.preferredGender ?? 'Everyone',
              minAge: _prefAgeRangeOverride?.start.round() ?? fetched.minAge,
              maxAge: _prefAgeRangeOverride?.end.round() ?? fetched.maxAge,
              onlyRealPhotos:
                  _prefOnlyRealPhotosOverride ?? fetched.onlyRealPhotos,
              moodTag: _editedProfile?.moodTag ?? fetched.moodTag,
              anthem: _editedProfile?.anthem ?? fetched.anthem,
              locationTag: _locationTagOverride ??
                  _editedProfile?.locationTag ??
                  fetched.locationTag,
              latitude: _latitudeOverride ??
                  _editedProfile?.latitude ??
                  fetched.latitude,
              longitude: _longitudeOverride ??
                  _editedProfile?.longitude ??
                  fetched.longitude,
              maxDistanceKm: _maxDistanceOverride?.round() ??
                  _editedProfile?.maxDistanceKm ??
                  fetched.maxDistanceKm,
              prompts: _promptsOverride ??
                  (_editedProfile != null
                      ? _editedProfile!.prompts
                      : fetched.prompts),
              blindMode: _blindModeOverride ?? fetched.blindMode,
              isPaused: _isPausedOverride ?? fetched.isPaused,
              isVerified: _verifiedOverride ?? fetched.isVerified,
              lastActiveAt: fetched.lastActiveAt,
              allowVoiceCalls:
                  _allowVoiceCallsOverride ?? fetched.allowVoiceCalls,
              allowVideoCalls:
                  _allowVideoCallsOverride ?? fetched.allowVideoCalls,
              intent: _editedProfile?.intent ?? fetched.intent,
              work: _editedProfile?.work ?? fetched.work,
              hometown: _editedProfile?.hometown ?? fetched.hometown,
              heightCm: _editedProfile?.heightCm ?? fetched.heightCm,
              languages: _editedProfile != null
                  ? _editedProfile!.languages
                  : fetched.languages,
              voiceBioId:
                  _voiceBioRemoved ? null : (_voiceBioOverride ?? fetched.voiceBioId),
              photoCaptions: fetched.photoCaptions,
              showOnlineStatus: _showOnlineOverride ?? fetched.showOnlineStatus,
              sendReadReceipts:
                  _readReceiptsOverride ?? fetched.sendReadReceipts,
              showMbti: _showMbtiOverride ?? fetched.showMbti,
              hiddenUsernames:
                  _hiddenUsernamesOverride ?? fetched.hiddenUsernames,
            );
            final isVerified = user.isVerified || _verified;
            final avatarSeed =
                _avatarSeedOverride ?? '${user.firstName} ${user.lastName}';
            final photoUrl = VynkImages.userPhoto(
              userId: user.id,
              photoVersion: user.photoVersion,
              fallbackSeed: avatarSeed,
            );

            bodyChild = Column(
              key: const ValueKey('profile_loaded'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: VynkColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: VynkColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ProfileSegmentTab(
                            label: 'My Profile',
                            icon: Icons.person_outline_rounded,
                            selected: _activeTab == 0,
                            onTap: () => setState(() => _activeTab = 0),
                          ),
                        ),
                        Expanded(
                          child: _ProfileSegmentTab(
                            label: 'Settings',
                            icon: Icons.tune_rounded,
                            selected: _activeTab == 1,
                            onTap: () => setState(() => _activeTab = 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: VynkMotion.resolve(context, VynkMotion.fast),
                    child: _activeTab == 0
                        ? _buildMyProfileTab(context, user, isVerified, avatarSeed, photoUrl)
                        : _buildSettingsTab(context, user),
                  ),
                ),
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
    final updated = await showModalBottomSheet<UserProfile>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _EditProfileSheet(user: user),
    );
    if (updated != null && mounted) {
      setState(() {
        _editedProfile = updated;
      });
    }
  }

  Future<void> _openPhotoStyleSheet(
    UserProfile user,
    String currentSeed,
  ) async {
    final res = await showModalBottomSheet<
        ({String? photoVersion, List<String> photos})>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _PhotoPickerSheet(
        userId: user.id,
        initialPhotos: user.photos,
        currentPhotoVersion: user.photoVersion,
        currentSeed: currentSeed,
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _photosOverride = res.photos;
        _photoRemoved = res.photos.isEmpty && res.photoVersion == null;
        _photoVersionOverride = res.photoVersion;
      });
    }
  }

  Future<void> _openEditPromptsSheet(UserProfile user) async {
    final defaults = user.prompts.isNotEmpty
        ? user.prompts
        : _promptEntries(user)
            .map((e) => {'question': e.$1, 'answer': e.$2})
            .toList();
    final updated = await showModalBottomSheet<List<Map<String, String>>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditPromptsSheet(initialPrompts: defaults),
    );
    if (updated != null && mounted) {
      setState(() => _promptsOverride = updated);
    }
  }

  Future<void> _openSecondLookSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _SecondLookSheet(),
    );
  }

  Future<void> _openChangePasswordSheet() async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ChangePasswordSheet(),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated.')),
      );
    }
  }

  Future<void> _openHiddenUsersSheet(List<String> initial) async {
    final updated = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _HiddenUsersSheet(initial: initial),
    );
    if (updated != null && mounted) {
      setState(() => _hiddenUsernamesOverride = updated);
    }
  }

  Future<void> _openBlockedUsersSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _BlockedUsersSheet(),
    );
  }

  Future<void> _openFeedbackSheet() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _FeedbackSheet(),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks! Your feedback was sent.')),
      );
    }
  }

  void _showPersonalityCardDialog(UserProfile user) {
    final mbti = user.mbti ?? 'ENFP';
    final summary =
        '${user.firstName} on Vynk · $mbti · ${(user.interests.take(3)).join(', ')}';
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: VynkColors.heroGradient,
            borderRadius: BorderRadius.circular(26),
            boxShadow: VynkColors.primaryGlow(opacity: 0.4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 32),
              const SizedBox(height: 10),
              Text(
                mbti,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                ),
              ),
              Text(
                '${user.firstName} ${user.lastName}',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if ((user.username ?? '').isNotEmpty)
                Text(
                  '@${user.username}',
                  style: GoogleFonts.outfit(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                user.bio?.isNotEmpty == true
                    ? user.bio!
                    : 'Matched on real compatibility & personality.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('Close'),
                    ),
                  ),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: summary));
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Personality summary copied!'),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: VynkColors.primary,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleDeleteAccount() async {
    try {
      NotificationService.instance.stopPolling(clearCounts: true);
      await _api.deleteAccount();
      if (!mounted) return;
      context.go('/auth/login');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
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



  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Log out of Vynk?',
          style: GoogleFonts.outfit(
              color: VynkColors.textPrimary, fontWeight: FontWeight.w800),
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
      NotificationService.instance.stopPolling(clearCounts: true);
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

  Future<void> _openTrustedContactSheet() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final nameCtrl =
        TextEditingController(text: prefs.getString('vynk_trusted_name') ?? '');
    final phoneCtrl =
        TextEditingController(text: prefs.getString('vynk_trusted_phone') ?? '');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Trusted Safety Contact',
                style: GoogleFonts.outfit(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Set a friend or family member to notify quickly with one tap from any accepted date plan.',
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  color: VynkColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Contact Name (e.g. Riya)',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Phone / WhatsApp Number (with country code)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 16),
              VynkButton(
                label: 'Save Trusted Contact',
                onPressed: () async {
                  await prefs.setString(
                    'vynk_trusted_name',
                    nameCtrl.text.trim(),
                  );
                  await prefs.setString(
                    'vynk_trusted_phone',
                    phoneCtrl.text.trim(),
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Trusted contact saved.'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Widget _buildMyProfileTab(
    BuildContext context,
    UserProfile user,
    bool isVerified,
    String avatarSeed,
    String photoUrl,
  ) {
    final galleryUrls = user.photos.isNotEmpty
        ? user.photos
            .map((pid) => VynkImages.userPhoto(
                  userId: user.id,
                  photoVersion: pid,
                  fallbackSeed: avatarSeed,
                ))
            .toList()
        : [photoUrl];
    return ListView(
      key: const ValueKey('tab_my_profile'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        // Hero Profile Showcase
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: VynkColors.borderSubtle),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.16,
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ),
          child: Column(
            children: [
              VynkScaleTap(
                semanticLabel: 'Change profile photo',
                onTap: () => _openPhotoStyleSheet(user, avatarSeed),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: VynkColors.heroGradient,
                      ),
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: VynkColors.surfaceLight,
                        backgroundImage: CachedNetworkImageProvider(photoUrl),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 2,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: VynkColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: VynkColors.surface,
                            width: 2.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      user.age != null
                          ? '${user.firstName} ${user.lastName}, ${user.age}'
                          : '${user.firstName} ${user.lastName}',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: VynkColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (isVerified) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.verified_rounded,
                      color: VynkColors.superLike,
                      size: 20,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (user.username != null && user.username!.isNotEmpty)
                    Text(
                      '@${user.username}',
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: VynkColors.primaryLight,
                      ),
                    )
                  else
                    GestureDetector(
                      onTap: () => _openEditProfileSheet(user),
                      child: Text(
                        '+ Set @username',
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: VynkColors.primary,
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  VynkPersonalityBadge(
                    mbti: user.mbti ?? 'ENFP',
                    fontSize: 11,
                  ),
                ],
              ),
              if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => setState(() => _bioExpanded = !_bioExpanded),
                  child: Text(
                    user.bio!,
                    maxLines: _bioExpanded ? null : 2,
                    overflow: _bioExpanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 13.5,
                      color: VynkColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              if ((user.locationTag ?? '').trim().isNotEmpty ||
                  (user.moodTag ?? '').trim().isNotEmpty ||
                  (user.anthem ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if ((user.locationTag ?? '').trim().isNotEmpty)
                      _HeaderMiniTag(
                        icon: Icons.location_on_outlined,
                        label: user.locationTag!.trim(),
                      ),
                    if ((user.moodTag ?? '').trim().isNotEmpty)
                      _HeaderMiniTag(
                        icon: Icons.auto_awesome_rounded,
                        label: user.moodTag!.trim(),
                      ),
                    if ((user.anthem ?? '').trim().isNotEmpty)
                      _HeaderMiniTag(
                        icon: Icons.music_note_rounded,
                        label: user.anthem!.trim(),
                      ),
                  ],
                ),
              ],
              if (!isVerified) ...[
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: _verifying
                      ? null
                      : () async {
                          HapticFeedback.lightImpact();
                          setState(() => _verifying = true);
                          try {
                            UserProfile updated;
                            try {
                              final picked = await ImagePicker().pickImage(
                                source: ImageSource.camera,
                                preferredCameraDevice: CameraDevice.front,
                                maxWidth: 720,
                                imageQuality: 75,
                              );
                              if (picked != null) {
                                final bytes = await picked.readAsBytes();
                                updated = await _api.verifyWithSelfie(bytes);
                              } else {
                                setState(() => _verifying = false);
                                return;
                              }
                            } catch (_) {
                              updated = await _api.verifyProfile();
                            }
                            if (!mounted) return;
                            setState(() {
                              _verified = updated.isVerified;
                              _verifiedOverride = updated.isVerified;
                              _verifying = false;
                            });
                            await _setBoolPref(
                              'vynk_verified',
                              updated.isVerified,
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Profile verified! Checkmark added.',
                                ),
                              ),
                            );
                          } catch (e) {
                            if (!mounted) return;
                            setState(() => _verifying = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                              ),
                            );
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: VynkColors.surfaceLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_verifying)
                          const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: VynkColors.primary,
                            ),
                          )
                        else
                          Icon(
                            Icons.verified_outlined,
                            color: VynkColors.textSecondary,
                            size: 15,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          'Verify with selfie',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: VynkButton(
                      label: 'Edit',
                      height: 44,
                      variant: VynkButtonVariant.secondary,
                      icon: Icons.edit_outlined,
                      onPressed: () => _openEditProfileSheet(user),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: VynkButton(
                      label: 'Photos',
                      height: 44,
                      variant: VynkButtonVariant.secondary,
                      icon: Icons.photo_library_outlined,
                      onPressed: () => _openPhotoStyleSheet(user, avatarSeed),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: VynkButton(
                      label: 'Share',
                      height: 44,
                      icon: Icons.ios_share_rounded,
                      onPressed: () => _openShareProfileSheet(user, photoUrl),
                    ),
                  ),
                  const SizedBox(width: 8),
                  VynkScaleTap(
                    semanticLabel: 'My QR and Scan QR',
                    onTap: () => _openQrDialog(user),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: const Icon(
                        Icons.qr_code_rounded,
                        color: VynkColors.primaryLight,
                        size: 21,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Photos Showcase Strip
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.14,
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'My Photos (${galleryUrls.length})',
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: VynkColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openPhotoStyleSheet(user, avatarSeed),
                    child: const Text('Manage'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 108,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: galleryUrls.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) {
                    if (idx == galleryUrls.length) {
                      return VynkScaleTap(
                        onTap: () => _openPhotoStyleSheet(user, avatarSeed),
                        child: Container(
                          width: 84,
                          decoration: BoxDecoration(
                            color: VynkColors.surfaceLight,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: VynkColors.borderSubtle,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.add_a_photo_outlined,
                                color: VynkColors.primaryLight,
                                size: 22,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Add photo',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  color: VynkColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return VynkScaleTap(
                      onTap: () => VynkPhotoGalleryScreen.open(
                        context,
                        urls: galleryUrls,
                        initialIndex: idx,
                        title: '${user.firstName}\'s Photos',
                        protectScreen: DeviceSecurityService
                            .instance.globalProtectionEnabled.value,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 84,
                          child: CachedNetworkImage(
                            imageUrl: galleryUrls[idx],
                            fit: BoxFit.cover,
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
        const SizedBox(height: 16),

        if ((user.anthem ?? '').trim().isNotEmpty) ...[
          AnthemPreviewCard(anthem: user.anthem!.trim(), compact: true),
          const SizedBox(height: 16),
        ],

        // About & Essentials
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.14,
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'About Me',
                style: GoogleFonts.outfit(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _bioRow('Gender', user.gender ?? 'Not specified'),
              if ((user.intent ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                _bioRow('Looking for', user.intent!),
              ],
              if ((user.work ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                _bioRow('Work', user.work!),
              ],
              if ((user.hometown ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                _bioRow('From', user.hometown!),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: (user.interests.isNotEmpty
                        ? user.interests
                        : ['Coffee', 'Design', 'Music', 'Travel', 'Art'])
                    .map((e) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: VynkColors.surfaceLight,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      e,
                      style: GoogleFonts.outfit(
                        color: VynkColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _VoiceBioSection(
          voiceBioId: user.voiceBioId,
          onUpdated: (newId) => setState(() {
            _voiceBioOverride = newId;
            _voiceBioRemoved = newId == null;
          }),
        ),
        const SizedBox(height: 18),

        // Profile prompts
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Profile Prompts',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: VynkColors.textPrimary,
              ),
            ),
            TextButton.icon(
              onPressed: () => _openEditPromptsSheet(user),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Edit'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...(user.prompts.isNotEmpty
                ? user.prompts
                    .map((p) => (p['question'] ?? '', p['answer'] ?? ''))
                    .toList()
                : _promptEntries(user))
            .map(
          (entry) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: VynkColors.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: VynkColors.surfaceShadow(
                opacity: 0.1,
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.$1,
                  style: GoogleFonts.outfit(
                    color: VynkColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  entry.$2,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Share Card & Personality Tools
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.14,
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.share_rounded,
                  color: VynkColors.primary,
                ),
                title: Text(
                  'Share Your Vynk Profile on WhatsApp',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Invite friends to view your profile & check compatibility',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: () => _openShareProfileSheet(user, photoUrl),
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.insights_rounded,
                  color: VynkColors.accentLight,
                ),
                title: Text(
                  'Swipe Analytics & Insights',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'See your top compatible personality types & trends',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: () => context.push('/analytics'),
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.badge_outlined,
                  color: VynkColors.primaryLight,
                ),
                title: Text(
                  'Share Personality Card',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Preview & copy your ${user.mbti ?? "MBTI"} summary',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: () => _showPersonalityCardDialog(user),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildSettingsTab(BuildContext context, UserProfile user) {
    final quickCities = const [
      'Bengaluru',
      'Mumbai',
      'Delhi',
      'Hyderabad',
      'Pune',
      'Chennai',
      'Goa',
    ];
    return ListView(
      key: const ValueKey('tab_settings'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        // Location & Distance Settings
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.14,
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Location & Radius',
                    style: GoogleFonts.outfit(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: VynkColors.textPrimary,
                    ),
                  ),
                  if (user.latitude != null && user.longitude != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: VynkColors.success.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'GPS Active',
                        style: GoogleFonts.outfit(
                          color: VynkColors.success,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                (user.locationTag ?? '').trim().isNotEmpty
                    ? 'Current city: ${user.locationTag}'
                    : 'Set your city or use GPS to see distance to matches.',
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  color: VynkColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              VynkButton(
                label: _detectingLocation
                    ? 'Detecting location...'
                    : 'Use Current GPS Location',
                height: 44,
                loading: _detectingLocation,
                variant: VynkButtonVariant.secondary,
                icon: Icons.my_location_rounded,
                onPressed: _detectingLocation ? null : _detectAndSaveLocation,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: quickCities.map((city) {
                  final active = (user.locationTag ?? '').toLowerCase() ==
                      city.toLowerCase();
                  return VynkScaleTap(
                    onTap: () async {
                      setState(() => _locationTagOverride = city);
                      try {
                        final updated = await _api.updateProfile(locationTag: city);
                        if (mounted) {
                          setState(() {
                            _latitudeOverride = updated.latitude;
                            _longitudeOverride = updated.longitude;
                          });
                        }
                      } catch (_) {}
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        gradient: active ? VynkColors.heroGradient : null,
                        color: active ? null : VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(14),
                        border: active
                            ? null
                            : Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Text(
                        city,
                        style: GoogleFonts.outfit(
                          color:
                              active ? Colors.white : VynkColors.textSecondary,
                          fontSize: 12,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Maximum Distance',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    '${user.maxDistanceKm} km',
                    style: GoogleFonts.outfit(
                      color: VynkColors.primaryLight,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Slider(
                value: user.maxDistanceKm.clamp(10, 500).toDouble(),
                min: 10,
                max: 500,
                divisions: 49,
                activeColor: VynkColors.primary,
                inactiveColor: VynkColors.surfaceLight,
                onChanged: (v) => setState(() => _maxDistanceOverride = v),
                onChangeEnd: (v) async {
                  try {
                    await _api.updateProfile(maxDistanceKm: v.round());
                  } catch (_) {}
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Privacy & Screenshot Shield
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.14,
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Privacy & Protection',
                style: GoogleFonts.outfit(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<bool>(
                valueListenable:
                    DeviceSecurityService.instance.globalProtectionEnabled,
                builder: (ctx, protected, _) => _PreferenceRow(
                  title: 'Block Screenshots (FLAG_SECURE)',
                  subtitle:
                      'Prevent screenshots & screen recording on Android (View-Once photos are always protected)',
                  value: protected,
                  onChanged: (v) =>
                      DeviceSecurityService.instance.setGlobalProtection(v),
                ),
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              ValueListenableBuilder<bool>(
                valueListenable:
                    DeviceSecurityService.instance.biometricLockEnabled,
                builder: (ctx, bioEnabled, _) => _PreferenceRow(
                  title: 'App Biometric Lock',
                  subtitle:
                      'Require fingerprint, face, or device PIN when opening Vynk',
                  value: bioEnabled,
                  onChanged: (v) =>
                      DeviceSecurityService.instance.setBiometricLockEnabled(v),
                ),
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              ValueListenableBuilder<bool>(
                valueListenable:
                    DeviceSecurityService.instance.screenshotDetectionEnabled,
                builder: (ctx, detectOn, _) => _PreferenceRow(
                  title: 'Screenshot Alerts & Watermark',
                  subtitle:
                      'Alert when a screenshot occurs and watermark private galleries',
                  value: detectOn,
                  onChanged: (v) => DeviceSecurityService.instance
                      .setScreenshotDetectionEnabled(v),
                ),
              ),
              ValueListenableBuilder<List<String>>(
                valueListenable: DeviceSecurityService.instance.screenshotLogs,
                builder: (ctx, logs, _) {
                  if (logs.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: InkWell(
                      onTap: () => _openScreenshotLogsSheet(logs),
                      child: Text(
                        'View ${logs.length} recent screenshot alert${logs.length == 1 ? '' : 's'} →',
                        style: GoogleFonts.outfit(
                          color: VynkColors.gold,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              ValueListenableBuilder<bool>(
                valueListenable:
                    DeviceSecurityService.instance.shakeReportEnabled,
                builder: (ctx, shakeOn, _) => _PreferenceRow(
                  title: 'Shake to Report Issue',
                  subtitle:
                      'Shake your phone anywhere in Vynk to send a bug report quickly',
                  value: shakeOn,
                  onChanged: (v) =>
                      DeviceSecurityService.instance.setShakeReportEnabled(v),
                ),
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Voice Calls',
                subtitle:
                    "Turn off if you don't want to get voice calls from someone",
                value: user.allowVoiceCalls,
                onChanged: (v) async {
                  setState(() => _allowVoiceCallsOverride = v);
                  try {
                    await _api.updateProfile(allowVoiceCalls: v);
                  } catch (_) {}
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Video Calls',
                subtitle:
                    "Turn off if you don't want to get video calls from someone",
                value: user.allowVideoCalls,
                onChanged: (v) async {
                  setState(() => _allowVideoCallsOverride = v);
                  try {
                    await _api.updateProfile(allowVideoCalls: v);
                  } catch (_) {}
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Show Online Status',
                subtitle: 'Let matches see when you are active now',
                value: user.showOnlineStatus,
                onChanged: (v) async {
                  setState(() => _showOnlineOverride = v);
                  try {
                    await _api.updateProfile(showOnlineStatus: v);
                  } catch (_) {}
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Send Read Receipts',
                subtitle: 'Show blue ticks when you read messages',
                value: user.sendReadReceipts,
                onChanged: (v) async {
                  setState(() => _readReceiptsOverride = v);
                  try {
                    await _api.updateProfile(sendReadReceipts: v);
                  } catch (_) {}
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Appearance & Discovery Preferences
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.14,
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Appearance & Discovery',
                style: GoogleFonts.outfit(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<bool>(
                valueListenable: VynkThemeController.instance.isDarkNotifier,
                builder: (ctx, isDark, _) => _PreferenceRow(
                  title: 'Light Mode',
                  subtitle: 'Switch between light and dark appearance',
                  value: !isDark,
                  onChanged: (_) => VynkThemeController.instance.toggle(),
                ),
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Show Personality Type',
                subtitle: 'Display your MBTI badge on Discover cards',
                value: user.showMbti,
                onChanged: (v) async {
                  setState(() => _showMbtiOverride = v);
                  _setBoolPref('vynk_pref_show_mbti', v);
                  try {
                    await _api.updateProfile(showMbti: v);
                  } catch (_) {}
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Match Alerts',
                subtitle: 'Highlight new likes and chemistry picks',
                value: _matchAlerts,
                onChanged: (v) {
                  setState(() => _matchAlerts = v);
                  _setBoolPref('vynk_pref_alerts', v);
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Real Photos Only',
                subtitle: 'Show only people who uploaded a real PFP',
                value: user.onlyRealPhotos,
                onChanged: (v) async {
                  setState(() => _prefOnlyRealPhotosOverride = v);
                  try {
                    await _api.updateProfile(onlyRealPhotos: v);
                  } catch (_) {}
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Blind Vibe Mode',
                subtitle: 'Blur photos until 3+ messages are exchanged',
                value: user.blindMode,
                onChanged: (v) async {
                  setState(() => _blindModeOverride = v);
                  try {
                    await _api.updateProfile(blindMode: v);
                  } catch (_) {}
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Pause Discovery (Incognito)',
                subtitle: 'Hide your card from Discover temporarily',
                value: user.isPaused,
                onChanged: (v) async {
                  setState(() => _isPausedOverride = v);
                  try {
                    await _api.updateProfile(isPaused: v);
                  } catch (_) {}
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 12),
              _PreferenceRow(
                title: 'Quiet Hours (11 PM – 8 AM)',
                subtitle: 'Mute incoming alert sounds overnight',
                value: _quietHours,
                onChanged: (v) {
                  setState(() => _quietHours = v);
                  _setBoolPref('vynk_pref_quiet_hours', v);
                },
              ),
              Divider(color: VynkColors.borderSubtle, height: 18),
              Text(
                'Interested In',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Everyone', 'Female', 'Male', 'Non-binary'].map((g) {
                  final active = (user.preferredGender ?? 'Everyone')
                          .toLowerCase() ==
                      g.toLowerCase();
                  return VynkScaleTap(
                    onTap: () async {
                      setState(() => _prefGenderOverride = g);
                      try {
                        await _api.updateProfile(preferredGender: g);
                      } catch (_) {}
                    },
                    child: AnimatedContainer(
                      duration: VynkMotion.resolve(context, VynkMotion.fast),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: active ? VynkColors.heroGradient : null,
                        color: active ? null : VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                        border: active
                            ? null
                            : Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Text(
                        g,
                        style: GoogleFonts.outfit(
                          color:
                              active ? Colors.white : VynkColors.textSecondary,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Age Range',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    '${user.minAge} – ${user.maxAge >= 65 ? "65+" : user.maxAge}',
                    style: GoogleFonts.outfit(
                      color: VynkColors.primaryLight,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              RangeSlider(
                values: RangeValues(
                  user.minAge.clamp(18, 65).toDouble(),
                  user.maxAge.clamp(18, 65).toDouble(),
                ),
                min: 18,
                max: 65,
                divisions: 47,
                activeColor: VynkColors.primary,
                inactiveColor: VynkColors.surfaceLight,
                onChanged: (rv) {
                  setState(() => _prefAgeRangeOverride = rv);
                },
                onChangeEnd: (rv) async {
                  final minA = rv.start.round();
                  final maxA = rv.end.round() >= 65 ? 99 : rv.end.round();
                  try {
                    await _api.updateProfile(minAge: minA, maxAge: maxA);
                  } catch (_) {}
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Safety & Account
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: VynkColors.surfaceShadow(
              opacity: 0.14,
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Safety & Account',
                style: GoogleFonts.outfit(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.bolt_rounded,
                  color: VynkColors.primary,
                ),
                title: Text(
                  'MBTI Chemistry Calculator',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Check compatibility by @username or type',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: () => context.push('/calculator'),
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.replay_rounded,
                  color: VynkColors.primaryLight,
                ),
                title: Text(
                  'Second Look',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Review profiles you previously passed',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: _openSecondLookSheet,
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.lock_reset_rounded,
                  color: VynkColors.accentLight,
                ),
                title: Text(
                  'Change Password',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Update your account credentials',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: _openChangePasswordSheet,
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.visibility_off_outlined,
                  color: VynkColors.primaryLight,
                ),
                title: Text(
                  'Hide Known People',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  user.hiddenUsernames.isEmpty
                      ? 'Block specific @usernames from Discover'
                      : '${user.hiddenUsernames.length} hidden @usernames',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: () => _openHiddenUsersSheet(user.hiddenUsernames),
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.block_rounded,
                  color: VynkColors.nope,
                ),
                title: Text(
                  'Blocked Users',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'View and unblock people you previously blocked',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: _openBlockedUsersSheet,
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.bug_report_outlined,
                  color: VynkColors.gold,
                ),
                title: Text(
                  'Send Feedback / Report Bug',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Share ideas or issues straight with the Vynk team',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: _openFeedbackSheet,
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.shield_outlined,
                  color: VynkColors.success,
                ),
                title: Text(
                  'Trusted Safety Contact',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Used for 1-tap Date Check-in alerts via WhatsApp or SMS',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: _openTrustedContactSheet,
              ),
              Divider(color: VynkColors.borderSubtle, height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.gavel_rounded,
                  color: VynkColors.superLike,
                ),
                title: Text(
                  'Legal, Privacy & My Data',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Terms, Privacy Policy, Community Safety & Data Export',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: VynkColors.textMuted,
                ),
                onTap: () => showLegalCenterSheet(
                  context,
                  showDataExport: true,
                ),
              ),
              Divider(color: VynkColors.borderSubtle, height: 14),
              VynkButton(
                label: 'Log Out',
                icon: Icons.logout_rounded,
                height: 46,
                variant: VynkButtonVariant.secondary,
                onPressed: () => _logout(context),
              ),
              const SizedBox(height: 14),
              Text(
                'Danger Zone — Press and hold to permanently delete your account.',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              VynkHoldConfirmButton(
                label: 'Hold to Delete Account',
                holdingLabel: 'Keep holding to delete...',
                confirmedLabel: 'Deleting account...',
                onConfirmed: _handleDeleteAccount,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Future<void> _detectAndSaveLocation() async {
    setState(() => _detectingLocation = true);
    try {
      final res = await DeviceSecurityService.instance.getCurrentLocation();
      if (!mounted) return;
      if (res == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'GPS auto-detect is available on Android — pick your city below.',
            ),
          ),
        );
        return;
      }
      final cityName = res.city.isNotEmpty ? res.city : 'Near You';
      final updated = await _api.updateProfile(
        locationTag: cityName,
        latitude: res.latitude,
        longitude: res.longitude,
      );
      if (!mounted) return;
      setState(() {
        _locationTagOverride = updated.locationTag;
        _latitudeOverride = updated.latitude;
        _longitudeOverride = updated.longitude;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Location updated to $cityName.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _detectingLocation = false);
    }
  }

  void _openQrDialog(UserProfile user) {
    final handle = (user.username != null && user.username!.isNotEmpty)
        ? user.username!
        : '${user.firstName.toLowerCase()}${user.lastName.toLowerCase()}';
    showVynkQrSheet(
      context,
      handle: handle,
      displayName: '${user.firstName} ${user.lastName}',
      mbti: user.mbti ?? 'VYNK',
      onUsernameResolved: (target) {
        if (!mounted) return;
        context.push('/u/${Uri.encodeComponent(target)}');
      },
    );
  }

  Future<void> _openScreenshotLogsSheet(List<String> logs) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Screenshot Activity Log',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      DeviceSecurityService.instance.clearScreenshotLogs();
                      Navigator.pop(ctx);
                    },
                    child: const Text('Clear'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...logs.take(10).map(
                    (entry) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.privacy_tip_outlined,
                            size: 16,
                            color: VynkColors.gold,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry,
                              style: GoogleFonts.outfit(
                                color: VynkColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openShareProfileSheet(UserProfile user, String photoUrl) async {
    final handle = (user.username != null && user.username!.isNotEmpty)
        ? user.username!
        : '${user.firstName.toLowerCase()}${user.lastName.toLowerCase()}';
    final profileUrl = 'https://vynk.app/u/$handle';
    final shareText =
        'Hey! I am on Vynk ✨ (@$handle) — join Vynk to watch my profile & check our compatibility: $profileUrl';
    final posterKey = GlobalKey();
    bool exportingPoster = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Share Your Vynk Profile',
                  style: GoogleFonts.outfit(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: VynkColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Export a PNG poster for WhatsApp Status / Instagram, or share your invite link.',
                  style: GoogleFonts.outfit(
                    fontSize: 12.5,
                    color: VynkColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                RepaintBoundary(
                  key: posterKey,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF141122), Color(0xFF23173C)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: VynkColors.primary.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const VynkLogo(height: 24),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                user.mbti ?? 'VYNK',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor: VynkColors.surfaceLight,
                              backgroundImage:
                                  CachedNetworkImageProvider(photoUrl),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${user.firstName} ${user.lastName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 19,
                                    ),
                                  ),
                                  Text(
                                    '@$handle',
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.primaryLight,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if ((user.locationTag ?? '')
                                      .trim()
                                      .isNotEmpty)
                                    Text(
                                      user.locationTag!.trim(),
                                      style: GoogleFonts.outfit(
                                        color: Colors.white70,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            VynkQrWidget(data: profileUrl, size: 78),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'SWIPE LESS. CONNECT DEEPER. · Join Vynk to watch my profile',
                          style: GoogleFonts.outfit(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                VynkButton(
                  label: exportingPoster
                      ? 'Preparing PNG Poster...'
                      : 'Share Poster PNG (WhatsApp / IG)',
                  icon: Icons.image_outlined,
                  loading: exportingPoster,
                  onPressed: exportingPoster
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final nav = Navigator.of(ctx);
                          setSheetState(() => exportingPoster = true);
                          try {
                            final boundary = posterKey.currentContext
                                    ?.findRenderObject()
                                as RenderRepaintBoundary?;
                            if (boundary == null) {
                              throw Exception('Card still rendering');
                            }
                            final img = await boundary.toImage(pixelRatio: 3.0);
                            final byteData = await img.toByteData(
                              format: ui.ImageByteFormat.png,
                            );
                            if (byteData == null) {
                              throw Exception('Could not render PNG');
                            }
                            final pngBytes = byteData.buffer.asUint8List();
                            final shared = await DeviceSecurityService.instance
                                .shareImageBytes(
                              bytes: pngBytes,
                              text: shareText,
                              title: 'Share Vynk Poster',
                            );
                            if (!shared && !kIsWeb) {
                              final dir = await getTemporaryDirectory();
                              final out =
                                  '${dir.path}/vynk_poster_$handle.png';
                              // Best-effort clipboard copy if native chooser unavailable
                              await Clipboard.setData(
                                ClipboardData(text: shareText),
                              );
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Invite copied! Poster ready ($out).',
                                  ),
                                ),
                              );
                            } else if (!shared) {
                              await Clipboard.setData(
                                ClipboardData(text: shareText),
                              );
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Poster export shares natively on Android! Invite link copied.',
                                  ),
                                ),
                              );
                            }
                            nav.pop();
                          } catch (e) {
                            setSheetState(() => exportingPoster = false);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                              ),
                            );
                          }
                        },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: VynkButton(
                        label: 'WhatsApp Text',
                        icon: Icons.chat_rounded,
                        variant: VynkButtonVariant.secondary,
                        height: 44,
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final nav = Navigator.of(ctx);
                          final waUri = Uri.parse(
                            'https://wa.me/?text=${Uri.encodeComponent(shareText)}',
                          );
                          await Clipboard.setData(
                            ClipboardData(text: shareText),
                          );
                          final opened = await launchUrl(
                            waUri,
                            mode: LaunchMode.externalApplication,
                          );
                          nav.pop();
                          if (mounted && !opened) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Invite copied — paste it into WhatsApp!',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: VynkButton(
                        label: 'QR & Scanner',
                        icon: Icons.qr_code_scanner_rounded,
                        variant: VynkButtonVariant.secondary,
                        height: 44,
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openQrDialog(user);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                VynkButton(
                  label: 'Copy Invite Link',
                  icon: Icons.copy_rounded,
                  variant: VynkButtonVariant.outline,
                  height: 44,
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final nav = Navigator.of(ctx);
                    await Clipboard.setData(ClipboardData(text: shareText));
                    nav.pop();
                    if (mounted) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Vynk profile invite copied!'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileSegmentTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ProfileSegmentTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: VynkMotion.resolve(context, VynkMotion.fast),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: selected ? VynkColors.heroGradient : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : VynkColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.outfit(
                  color: selected ? Colors.white : VynkColors.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
  final _api = ApiService();
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;
  late final TextEditingController _ageController;
  late final TextEditingController _locationController;
  late final TextEditingController _anthemController;
  late final TextEditingController _workController;
  late final TextEditingController _hometownController;
  late final TextEditingController _heightController;
  late String _gender;
  String? _moodTag;
  String? _intent;
  late List<String> _interests;

  bool _saving = false;
  bool _saved = false;
  bool _locBusy = false;
  double? _detectedLat;
  double? _detectedLon;
  String? _error;

  Timer? _usernameDebounce;
  bool _checkingUsername = false;
  bool? _usernameAvailable;
  String? _usernameHint;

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
    _firstNameController = TextEditingController(text: widget.user.firstName);
    _lastNameController = TextEditingController(text: widget.user.lastName);
    _usernameController =
        TextEditingController(text: widget.user.username ?? '');
    _bioController = TextEditingController(text: widget.user.bio ?? '');
    _ageController = TextEditingController(text: '${widget.user.age ?? 22}');
    _locationController =
        TextEditingController(text: widget.user.locationTag ?? '');
    _anthemController = TextEditingController(text: widget.user.anthem ?? '');
    _workController = TextEditingController(text: widget.user.work ?? '');
    _hometownController =
        TextEditingController(text: widget.user.hometown ?? '');
    _heightController = TextEditingController(
      text: widget.user.heightCm != null ? '${widget.user.heightCm}' : '',
    );
    _gender = widget.user.gender ?? 'Prefer not to say';
    _moodTag = widget.user.moodTag;
    _intent = widget.user.intent;
    _interests = List<String>.from(
      widget.user.interests.isNotEmpty
          ? widget.user.interests
          : ['Coffee', 'Music', 'Travel'],
    );
  }

  @override
  void dispose() {
    _usernameDebounce?.cancel();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    _ageController.dispose();
    _locationController.dispose();
    _anthemController.dispose();
    _workController.dispose();
    _hometownController.dispose();
    _heightController.dispose();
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
    if (cleaned == (widget.user.username ?? '').toLowerCase()) {
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = true;
        _usernameHint = 'Current username';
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
      _usernameHint = 'Checking availability...';
    });
    _usernameDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final res = await _api.checkUsername(cleaned);
        if (!mounted) return;
        setState(() {
          _checkingUsername = false;
          _usernameAvailable = res.valid && res.available;
          _usernameHint = res.valid
              ? (res.available
                  ? '@${res.username} is available'
                  : (res.reason ?? 'Taken'))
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

  Future<void> _save() async {
    final first = _firstNameController.text.trim();
    final last = _lastNameController.text.trim();
    final uname =
        _usernameController.text.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    final bio = _bioController.text.trim();
    final age = int.tryParse(_ageController.text.trim());

    if (first.isEmpty || last.isEmpty) {
      setState(() => _error = 'First and last name cannot be empty.');
      return;
    }
    if (uname.isNotEmpty && _usernameAvailable == false) {
      setState(() => _error = _usernameHint ?? 'Please choose an available username.');
      return;
    }
    if (age == null || age < 18 || age > 99) {
      setState(() => _error = 'Please enter a valid age (18–99).');
      return;
    }

    final heightText = _heightController.text.trim();
    int? parsedHeight;
    if (heightText.isNotEmpty) {
      parsedHeight = int.tryParse(heightText);
      if (parsedHeight == null || parsedHeight < 120 || parsedHeight > 230) {
        setState(() => _error = 'Height must be between 120 and 230 cm.');
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final updated = await _api.updateProfile(
        firstName: first,
        lastName: last,
        username: uname.isNotEmpty ? uname : null,
        age: age,
        gender: _gender,
        bio: bio,
        interests: _interests,
        locationTag: _locationController.text.trim(),
        latitude: _detectedLat,
        longitude: _detectedLon,
        anthem: _anthemController.text.trim(),
        moodTag: _moodTag ?? '',
        intent: _intent ?? '',
        work: _workController.text.trim(),
        hometown: _hometownController.text.trim(),
        heightCm: parsedHeight,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      await Future<void>.delayed(VynkMotion.confirmPause);
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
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
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _firstNameController,
                      style: TextStyle(color: VynkColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'First Name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _lastNameController,
                      style: TextStyle(color: VynkColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Last Name',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _usernameController,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: _onUsernameChanged,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Username',
                  hintText: 'e.g. aaradhya_01',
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
                Text(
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
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _bioController,
                maxLines: 2,
                maxLength: 180,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Bio',
                  hintText: 'A quick line about your vibe...',
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _locationController,
                maxLength: 48,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'City / Campus',
                  hintText: 'e.g. Indiranagar, Bengaluru',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  suffixIcon: IconButton(
                    tooltip: 'Detect current GPS location',
                    onPressed: _locBusy
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            setState(() => _locBusy = true);
                            try {
                              final res = await DeviceSecurityService.instance
                                  .getCurrentLocation();
                              if (!mounted) return;
                              if (res != null) {
                                _detectedLat = res.latitude;
                                _detectedLon = res.longitude;
                                if (res.city.isNotEmpty) {
                                  _locationController.text = res.city;
                                }
                              } else {
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'GPS auto-detect is available on Android — type your city above.',
                                    ),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e.toString().replaceFirst('Exception: ', ''),
                                  ),
                                ),
                              );
                            } finally {
                              if (mounted) setState(() => _locBusy = false);
                            }
                          },
                    icon: _locBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _anthemController,
                maxLength: 64,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Favorite Anthem',
                  hintText: 'Song & artist on repeat',
                  prefixIcon: Icon(Icons.music_note_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _workController,
                maxLength: 60,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Work / College',
                  hintText: 'e.g. Designer · IIT Delhi',
                  prefixIcon: Icon(Icons.work_outline_rounded),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _hometownController,
                      maxLength: 48,
                      style: TextStyle(color: VynkColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Hometown',
                        counterText: '',
                        prefixIcon: Icon(Icons.home_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _heightController,
                      keyboardType: TextInputType.number,
                      maxLength: 3,
                      style: TextStyle(color: VynkColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Height cm',
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Looking For',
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
                children: const [
                  'Long-term',
                  'Short-term',
                  'Figuring it out',
                  'New friends',
                ].map((intent) {
                  final active = _intent == intent;
                  return ChoiceChip(
                    label: Text(intent),
                    selected: active,
                    onSelected: (sel) {
                      setState(() => _intent = sel ? intent : null);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text(
                'Current Vibe',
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
                children: const [
                  'Coffee Run',
                  'Deep Talk',
                  'Chill',
                  'Spontaneous',
                  'Late Night',
                ].map((mood) {
                  final active = _moodTag == mood;
                  return ChoiceChip(
                    label: Text(mood),
                    selected: active,
                    onSelected: (sel) {
                      setState(() => _moodTag = sel ? mood : null);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                style: TextStyle(color: VynkColors.textPrimary),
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
                style: TextStyle(color: VynkColors.textPrimary),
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
  final String userId;
  final List<String> initialPhotos;
  final String? currentPhotoVersion;
  final String currentSeed;

  const _PhotoPickerSheet({
    required this.userId,
    required this.initialPhotos,
    this.currentPhotoVersion,
    required this.currentSeed,
  });

  @override
  State<_PhotoPickerSheet> createState() => _PhotoPickerSheetState();
}

class _PhotoPickerSheetState extends State<_PhotoPickerSheet> {
  final _api = ApiService();
  final _picker = ImagePicker();

  late List<String> _photos;
  String? _primaryVersion;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _photos = List<String>.from(widget.initialPhotos);
    if (_photos.isEmpty && widget.currentPhotoVersion != null) {
      _photos = [widget.currentPhotoVersion!];
    }
    _primaryVersion = widget.currentPhotoVersion ??
        (_photos.isNotEmpty ? _photos.first : null);
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    if (_photos.length >= 6) {
      setState(() => _error = 'Maximum 6 photos allowed. Delete one first.');
      return;
    }
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 78,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 1500000) {
        setState(() => _error = 'Selected photo is too large (max 1.5 MB).');
        return;
      }
      final nameLower = picked.name.toLowerCase();
      final ct = nameLower.endsWith('.png')
          ? 'image/png'
          : nameLower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';

      setState(() {
        _busy = true;
        _error = null;
      });
      final res = await _api.uploadProfilePhoto(
        bytes,
        contentType: ct,
        setPrimary: _photos.isEmpty,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _photos = res.photos;
        _primaryVersion = res.photoVersion;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _makePrimary(String photoId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await _api.setPrimaryPhoto(photoId);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _photos = res.photos;
        _primaryVersion = res.photoVersion;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _movePhoto(int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= _photos.length) return;
    final next = List<String>.from(_photos);
    final item = next.removeAt(index);
    next.insert(target, item);
    setState(() {
      _busy = true;
      _photos = next;
      _primaryVersion = next.first;
    });
    try {
      await _api.reorderPhotos(next);
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _editCaption(String photoId) async {
    final ctrl = TextEditingController();
    final cap = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Photo Caption',
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: TextField(
          controller: ctrl,
          maxLength: 80,
          style: TextStyle(color: VynkColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'e.g. Sunset walk in Goa',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (cap == null) return;
    try {
      await _api.updatePhotoCaption(photoId, cap);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo caption saved.')),
      );
    } catch (_) {}
  }

  Future<void> _deletePhoto(String photoId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await _api.deletePhotoById(photoId);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _photos = res.photos;
        _primaryVersion = res.photoVersion;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop((
            photoVersion: _primaryVersion,
            photos: _photos,
          ));
        }
      },
      child: SafeArea(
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Profile Photos (${_photos.length}/6)',
                      style: GoogleFonts.outfit(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: VynkColors.textPrimary,
                      ),
                    ),
                  ),
                  if (_busy)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Add up to 6 photos for your Discover carousel. Tap any photo to set it as your main PFP.',
                style: GoogleFonts.outfit(
                  color: VynkColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: GoogleFonts.outfit(
                    color: VynkColors.nope,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 6,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.85,
                ),
                itemBuilder: (ctx, i) {
                  if (i < _photos.length) {
                    final pid = _photos[i];
                    final isMain = i == 0;
                    final url = VynkImages.userPhoto(
                      userId: widget.userId,
                      photoVersion: pid,
                      fallbackSeed: widget.currentSeed,
                    );
                    return GestureDetector(
                      onTap: () => VynkPhotoGalleryScreen.open(
                        context,
                        urls: _photos
                            .map((p) => VynkImages.userPhoto(
                                  userId: widget.userId,
                                  photoVersion: p,
                                  fallbackSeed: widget.currentSeed,
                                ))
                            .toList(),
                        initialIndex: i,
                        title: 'Your Photos',
                      ),
                      onLongPress:
                          _busy || isMain ? null : () => _makePrimary(pid),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isMain
                                    ? VynkColors.primary
                                    : VynkColors.borderSubtle,
                                width: isMain ? 2 : 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: CachedNetworkImage(
                                imageUrl: url,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          if (isMain)
                            Positioned(
                              left: 6,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  gradient: VynkColors.heroGradient,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Main',
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            left: 4,
                            right: 4,
                            bottom: 4,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                if (i > 0)
                                  GestureDetector(
                                    onTap: _busy ? null : () => _movePhoto(i, -1),
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.65),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.chevron_left_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(width: 24),
                                GestureDetector(
                                  onTap: _busy ? null : () => _editCaption(pid),
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.65),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.short_text_rounded,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                  ),
                                ),
                                if (i < _photos.length - 1)
                                  GestureDetector(
                                    onTap: _busy ? null : () => _movePhoto(i, 1),
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.65),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(width: 24),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 4,
                            top: 4,
                            child: GestureDetector(
                              onTap: _busy ? null : () => _deletePhoto(pid),
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.7),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return GestureDetector(
                    onTap: _busy ? null : () => _pickAndUpload(ImageSource.gallery),
                    child: Container(
                      decoration: BoxDecoration(
                        color: VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: VynkColors.primaryLight,
                            size: 24,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Add',
                            style: GoogleFonts.outfit(
                              color: VynkColors.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: VynkButton(
                      label: 'Gallery',
                      icon: Icons.photo_library_rounded,
                      height: 46,
                      variant: VynkButtonVariant.secondary,
                      onPressed: _busy
                          ? null
                          : () => _pickAndUpload(ImageSource.gallery),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VynkButton(
                      label: 'Camera',
                      icon: Icons.camera_alt_rounded,
                      height: 46,
                      variant: VynkButtonVariant.secondary,
                      onPressed: _busy
                          ? null
                          : () => _pickAndUpload(ImageSource.camera),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              VynkButton(
                label: 'Done',
                height: 48,
                onPressed: () => Navigator.of(context).pop((
                  photoVersion: _primaryVersion,
                  photos: _photos,
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}



class _HeaderMiniTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeaderMiniTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: VynkColors.surfaceLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VynkColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: VynkColors.textMuted),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: VynkColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditPromptsSheet extends StatefulWidget {
  final List<Map<String, String>> initialPrompts;

  const _EditPromptsSheet({required this.initialPrompts});

  @override
  State<_EditPromptsSheet> createState() => _EditPromptsSheetState();
}

class _EditPromptsSheetState extends State<_EditPromptsSheet> {
  final _api = ApiService();
  late final List<TextEditingController> _questionCtrls;
  late final List<TextEditingController> _answerCtrls;
  bool _saving = false;
  String? _error;

  static const _bank = [
    'My ideal first date',
    'I will instantly vibe with',
    'Current life mood',
    'A green flag I always notice',
    'Two truths and a lie',
  ];

  @override
  void initState() {
    super.initState();
    _questionCtrls = List.generate(3, (i) {
      final q = i < widget.initialPrompts.length
          ? (widget.initialPrompts[i]['question'] ?? _bank[i])
          : _bank[i];
      return TextEditingController(text: q);
    });
    _answerCtrls = List.generate(3, (i) {
      final a = i < widget.initialPrompts.length
          ? (widget.initialPrompts[i]['answer'] ?? '')
          : '';
      return TextEditingController(text: a);
    });
  }

  @override
  void dispose() {
    for (final c in _questionCtrls) {
      c.dispose();
    }
    for (final c in _answerCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final prompts = <Map<String, String>>[];
    for (var i = 0; i < 3; i++) {
      final q = _questionCtrls[i].text.trim();
      final a = _answerCtrls[i].text.trim();
      if (q.isNotEmpty && a.isNotEmpty) {
        prompts.add({'question': q, 'answer': a});
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _api.updateProfile(prompts: prompts);
      if (!mounted) return;
      Navigator.of(context).pop(prompts);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit Profile Prompts',
                style: GoogleFonts.outfit(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Share up to 3 conversation starters on your profile.',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < 3; i++) ...[
                TextField(
                  controller: _questionCtrls[i],
                  maxLength: 70,
                  style: GoogleFonts.outfit(
                    color: VynkColors.primaryLight,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Prompt ${i + 1}',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _answerCtrls[i],
                  maxLines: 2,
                  maxLength: 180,
                  style: TextStyle(color: VynkColors.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Write your answer...',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (_error != null) ...[
                Text(
                  _error!,
                  style: GoogleFonts.outfit(color: VynkColors.nope, fontSize: 12),
                ),
                const SizedBox(height: 10),
              ],
              VynkButton(
                label: 'Save Prompts',
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecondLookSheet extends StatefulWidget {
  const _SecondLookSheet();

  @override
  State<_SecondLookSheet> createState() => _SecondLookSheetState();
}

class _SecondLookSheetState extends State<_SecondLookSheet> {
  final _api = ApiService();
  late Future<List<MatchItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.getPassedProfiles();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Second Look',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: VynkColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Changed your mind? Revisit people you passed earlier.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: VynkColors.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: FutureBuilder<List<MatchItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      'No passed profiles right now.',
                      style: GoogleFonts.outfit(color: VynkColors.textMuted),
                    ),
                  );
                }
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final m = items[idx];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: VynkColors.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: VynkColors.surfaceLight,
                            backgroundImage: CachedNetworkImageProvider(
                              VynkImages.userPhoto(
                                userId: m.matchUserId,
                                photoVersion: m.photoVersion,
                                fallbackSeed: m.name,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${m.name}${m.age != null ? ', ${m.age}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.w700,
                                    color: VynkColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${m.mbti} · ${m.compatibilityScore.toStringAsFixed(0)}% Chemistry',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    color: VynkColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Like now',
                            icon: const Icon(
                              Icons.favorite_rounded,
                              color: VynkColors.primary,
                            ),
                            onPressed: () async {
                              await _api.recordSwipe(
                                targetUserId: m.matchUserId,
                                action: 'like',
                              );
                              if (!context.mounted) return;
                              setState(() {
                                _future = _api.getPassedProfiles();
                              });
                            },
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _api = ApiService();
  final _currentCtrl = TextEditingController();
  final _nextCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _nextCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cur = _currentCtrl.text;
    final nxt = _nextCtrl.text;
    if (cur.isEmpty || nxt.length < 6) {
      setState(() => _error = 'New password must be at least 6 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _api.changePassword(currentPassword: cur, newPassword: nxt);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Change Password',
              style: GoogleFonts.outfit(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: VynkColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _currentCtrl,
              obscureText: true,
              style: TextStyle(color: VynkColors.textPrimary),
              decoration: const InputDecoration(
                labelText: 'Current Password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nextCtrl,
              obscureText: true,
              style: TextStyle(color: VynkColors.textPrimary),
              decoration: const InputDecoration(
                labelText: 'New Password (6+ chars)',
                prefixIcon: Icon(Icons.lock_reset_rounded),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: GoogleFonts.outfit(color: VynkColors.nope, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            VynkButton(
              label: 'Update Password',
              loading: _saving,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceBioSection extends StatefulWidget {
  final String? voiceBioId;
  final ValueChanged<String?> onUpdated;

  const _VoiceBioSection({
    required this.voiceBioId,
    required this.onUpdated,
  });

  @override
  State<_VoiceBioSection> createState() => _VoiceBioSectionState();
}

class _VoiceBioSectionState extends State<_VoiceBioSection> {
  final _api = ApiService();
  AudioRecorder? _recorder;
  AudioPlayer? _player;
  Timer? _timer;
  bool _recording = false;
  bool _uploading = false;
  bool _playing = false;
  int _secs = 0;

  @override
  void dispose() {
    _timer?.cancel();
    try {
      _recorder?.dispose();
    } catch (_) {}
    try {
      _player?.dispose();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      await _stopAndSave();
      return;
    }
    try {
      final rec = _recorder ??= AudioRecorder();
      if (!await rec.hasPermission()) return;
      var path = '';
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        path = '${dir.path}/vynk_vbio_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }
      await rec.start(
        RecordConfig(
          encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
          bitRate: 96000,
        ),
        path: path,
      );
      HapticFeedback.mediumImpact();
      setState(() {
        _recording = true;
        _secs = 0;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => _secs++);
        if (_secs >= 15) _stopAndSave();
      });
    } catch (_) {}
  }

  Future<void> _stopAndSave() async {
    _timer?.cancel();
    final durMs = (_secs * 1000).clamp(500, 15000);
    setState(() {
      _recording = false;
      _uploading = true;
    });
    try {
      final path = await _recorder?.stop();
      if (path != null && path.isNotEmpty) {
        final bytes = kIsWeb
            ? (await http.get(Uri.parse(path))).bodyBytes
            : await XFile(path).readAsBytes();
        final id = await _api.uploadVoiceBio(
          bytes,
          contentType: kIsWeb ? 'audio/webm' : 'audio/mp4',
          durationMs: durMs,
        );
        if (mounted) widget.onUpdated(id);
      }
    } catch (_) {}
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _togglePlay() async {
    final id = widget.voiceBioId;
    if (id == null) return;
    final player = _player ??= AudioPlayer();
    if (_playing) {
      await player.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    player.onPlayerComplete.first.then((_) {
      if (mounted) setState(() => _playing = false);
    });
    await player.play(UrlSource(VynkImages.chatAudioUrl(id)));
  }

  @override
  Widget build(BuildContext context) {
    final hasVoice = widget.voiceBioId != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: VynkColors.surfaceShadow(
          opacity: 0.14,
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ),
      child: Row(
        children: [
          Icon(
            _recording ? Icons.graphic_eq_rounded : Icons.mic_rounded,
            color: _recording ? VynkColors.nope : VynkColors.primaryLight,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '15s Voice Intro',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  _recording
                      ? 'Recording ${_secs}s / 15s (tap mic to save)'
                      : _uploading
                          ? 'Uploading voice prompt...'
                          : (hasVoice
                              ? 'Your voice prompt is live on your profile'
                              : 'Let matches hear your vibe before swiping'),
                  style: GoogleFonts.outfit(
                    color: VynkColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (hasVoice && !_recording) ...[
            IconButton(
              tooltip: _playing ? 'Pause voice intro' : 'Play voice intro',
              onPressed: _togglePlay,
              icon: Icon(
                _playing ? Icons.pause_circle_rounded : Icons.play_circle_rounded,
                color: VynkColors.primary,
                size: 30,
              ),
            ),
            IconButton(
              tooltip: 'Remove voice intro',
              onPressed: () async {
                await _api.deleteVoiceBio();
                if (mounted) widget.onUpdated(null);
              },
              icon: Icon(Icons.delete_outline_rounded, color: VynkColors.textMuted),
            ),
          ],
          IconButton(
            tooltip: _recording ? 'Stop & save' : 'Record voice intro',
            onPressed: _uploading ? null : _toggleRecord,
            icon: Icon(
              _recording ? Icons.stop_circle_rounded : Icons.fiber_manual_record_rounded,
              color: _recording ? VynkColors.nope : VynkColors.primary,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockedUsersSheet extends StatefulWidget {
  const _BlockedUsersSheet();

  @override
  State<_BlockedUsersSheet> createState() => _BlockedUsersSheetState();
}

class _BlockedUsersSheetState extends State<_BlockedUsersSheet> {
  final _api = ApiService();
  late Future<List<MatchItem>> _future;
  final Set<String> _unblockingIds = {};

  @override
  void initState() {
    super.initState();
    _future = _api.getBlockedUsers();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Blocked Users',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: VynkColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Unblocking lets someone appear again in Discover, search, and chats.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: VynkColors.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: FutureBuilder<List<MatchItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Could not load blocked users.',
                          style: GoogleFonts.outfit(color: VynkColors.textMuted),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () =>
                              setState(() => _future = _api.getBlockedUsers()),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      'No blocked accounts.',
                      style: GoogleFonts.outfit(color: VynkColors.textMuted),
                    ),
                  );
                }
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final m = items[idx];
                    final busy = _unblockingIds.contains(m.matchUserId);
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: VynkColors.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: VynkColors.surfaceLight,
                            backgroundImage: CachedNetworkImageProvider(
                              VynkImages.userPhoto(
                                userId: m.matchUserId,
                                photoVersion: m.photoVersion,
                                fallbackSeed: m.name,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.w700,
                                    color: VynkColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  m.username != null && m.username!.isNotEmpty
                                      ? '@${m.username} · ${m.mbti}'
                                      : m.mbti,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    color: VynkColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    setState(
                                      () => _unblockingIds.add(m.matchUserId),
                                    );
                                    try {
                                      await _api.unblockUser(m.matchUserId);
                                      if (!context.mounted) return;
                                      setState(() {
                                        _unblockingIds.remove(m.matchUserId);
                                        _future = _api.getBlockedUsers();
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Unblocked ${m.name}'),
                                        ),
                                      );
                                    } catch (e) {
                                      if (!context.mounted) return;
                                      setState(
                                        () => _unblockingIds.remove(m.matchUserId),
                                      );
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            e.toString().replaceFirst(
                                              'Exception: ',
                                              '',
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(86, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            child: Text(busy ? '...' : 'Unblock'),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HiddenUsersSheet extends StatefulWidget {
  final List<String> initial;

  const _HiddenUsersSheet({required this.initial});

  @override
  State<_HiddenUsersSheet> createState() => _HiddenUsersSheetState();
}

class _HiddenUsersSheetState extends State<_HiddenUsersSheet> {
  final _api = ApiService();
  final _ctrl = TextEditingController();
  late List<String> _hidden;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _hidden = List<String>.from(widget.initial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _saveList() async {
    setState(() => _saving = true);
    try {
      await _api.updateProfile(hiddenUsernames: _hidden);
      if (!mounted) return;
      Navigator.pop(context, _hidden);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Hide Known People',
              style: GoogleFonts.outfit(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: VynkColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'People you add here will not appear in your Discover stack.',
              style: GoogleFonts.outfit(fontSize: 12.5, color: VynkColors.textMuted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    style: TextStyle(color: VynkColors.textPrimary),
                    decoration: const InputDecoration(
                      hintText: '@username',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final u = _ctrl.text.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
                    if (u.isNotEmpty && !_hidden.contains(u)) {
                      setState(() {
                        _hidden.add(u);
                        _ctrl.clear();
                      });
                    }
                  },
                  style: ElevatedButton.styleFrom(minimumSize: const Size(76, 46)),
                  child: const Text('Add'),
                ),
              ],
            ),
            if (_hidden.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _hidden
                    .map(
                      (u) => Chip(
                        label: Text('@$u'),
                        onDeleted: () => setState(() => _hidden.remove(u)),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 16),
            VynkButton(label: 'Done', loading: _saving, onPressed: _saveList),
          ],
        ),
      ),
    );
  }
}

class _FeedbackSheet extends StatefulWidget {
  const _FeedbackSheet();

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  final _api = ApiService();
  final _ctrl = TextEditingController();
  String _category = 'bug';
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Send Feedback / Report Bug',
              style: GoogleFonts.outfit(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: VynkColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: ['bug', 'feature', 'safety'].map((c) {
                return ChoiceChip(
                  label: Text(c.toUpperCase()),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              maxLines: 3,
              style: TextStyle(color: VynkColors.textPrimary),
              decoration: const InputDecoration(
                hintText: 'Tell us what happened or what you would love next...',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: GoogleFonts.outfit(color: VynkColors.nope, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            VynkButton(
              label: 'Submit',
              loading: _sending,
              onPressed: () async {
                if (_ctrl.text.trim().length < 3) {
                  setState(() => _error = 'Please enter a short note.');
                  return;
                }
                setState(() {
                  _sending = true;
                  _error = null;
                });
                try {
                  await _api.submitFeedback(
                    category: _category,
                    message: _ctrl.text.trim(),
                  );
                  if (!context.mounted) return;
                  Navigator.pop(context, true);
                } catch (e) {
                  if (!mounted) return;
                  setState(() {
                    _sending = false;
                    _error = e.toString().replaceFirst('Exception: ', '');
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
