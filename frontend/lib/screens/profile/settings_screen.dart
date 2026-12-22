import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/device_security_service.dart';
import '../../services/push_service.dart';
import '../../theme.dart';
import '../../theme_controller.dart';
import '../../widgets/legal_center_sheet.dart';
import '../../widgets/values_dealbreakers_sheets.dart';
import '../../widgets/vynk_components.dart';

/// Shared state & action bridge between ProfileScreen and the multi-level Settings hierarchy.
class VynkSettingsDelegate {
  final ValueNotifier<UserProfile> user;
  final ValueNotifier<bool> verified;
  final ValueNotifier<bool> verifying;
  final ValueNotifier<bool> matchAlerts;
  final ValueNotifier<bool> quietHours;
  final ValueNotifier<bool> detectingLocation;

  final Future<void> Function() openEditProfile;
  final Future<void> Function() verifySelfie;
  final Future<void> Function() openChangePassword;
  final Future<void> Function() openSecondLook;
  final Future<void> Function(List<String> initial) openHiddenUsers;
  final Future<void> Function() openBlockedUsers;
  final Future<void> Function() openTrustedContact;
  final Future<void> Function(List<String> logs) openScreenshotLogs;
  final Future<void> Function() openFeedback;
  final Future<void> Function() openShareProfile;
  final Future<void> Function() detectLocation;
  final Future<void> Function(String city) selectCity;
  final Future<void> Function({
    String? preferredGender,
    int? minAge,
    int? maxAge,
    int? maxDistanceKm,
    bool? onlyRealPhotos,
    bool? blindMode,
    bool? isPaused,
    bool? allowVoiceCalls,
    bool? allowVideoCalls,
    bool? showOnlineStatus,
    bool? sendReadReceipts,
    bool? showMbti,
    bool? notifMessages,
    bool? notifMatchesLikes,
    bool? notifCalls,
    bool? notifDates,
    bool? notifShowPreview,
  }) updatePreference;
  final void Function(bool val) setMatchAlerts;
  final void Function(bool val) setQuietHours;
  final Future<void> Function(Map<String, dynamic> dealbreakers)? updateDealbreakers;
  final VoidCallback? replayProductTour;
  final Future<void> Function(BuildContext ctx) logout;
  final Future<void> Function() deleteAccount;

  const VynkSettingsDelegate({
    required this.user,
    required this.verified,
    required this.verifying,
    required this.matchAlerts,
    required this.quietHours,
    required this.detectingLocation,
    required this.openEditProfile,
    required this.verifySelfie,
    required this.openChangePassword,
    required this.openSecondLook,
    required this.openHiddenUsers,
    required this.openBlockedUsers,
    required this.openTrustedContact,
    required this.openScreenshotLogs,
    required this.openFeedback,
    required this.openShareProfile,
    required this.detectLocation,
    required this.selectCity,
    required this.updatePreference,
    required this.setMatchAlerts,
    required this.setQuietHours,
    this.updateDealbreakers,
    this.replayProductTour,
    required this.logout,
    required this.deleteAccount,
  });
}

Future<T?> pushVynkSubpage<T>(BuildContext context, Widget page) {
  final reduce = VynkMotion.reduceMotion(context);
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      transitionDuration:
          reduce ? Duration.zero : VynkMotion.level2,
      reverseTransitionDuration:
          reduce ? Duration.zero : VynkMotion.normal,
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        if (reduce) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: VynkMotion.easeOut,
          reverseCurve: VynkMotion.easeIn,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.06, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class VynkSettingsScreen extends StatelessWidget {
  final VynkSettingsDelegate delegate;

  const VynkSettingsScreen({super.key, required this.delegate});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: VynkBackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        centerTitle: false,
        title: Text('Settings', style: VynkText.screenTitle(context)),
      ),
      body: ValueListenableBuilder<UserProfile>(
        valueListenable: delegate.user,
        builder: (context, user, _) {
          final prefGender = user.preferredGender ?? 'Everyone';
          final ageLabel =
              '${user.minAge}–${user.maxAge >= 65 ? "65+" : user.maxAge}';
          final cityLabel = (user.locationTag ?? '').trim();
          final discoverySummary = [
            prefGender,
            ageLabel,
            if (cityLabel.isNotEmpty) cityLabel,
          ].join(' · ');

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
            children: [
              // 1. Your Account
              VynkListSection(
                heading: 'Your Account',
                children: [
                  VynkListRow(
                    icon: Icons.person_outline_rounded,
                    title: 'Edit Profile',
                    subtitle: 'Name, bio, photos, anthem & prompts',
                    onTap: delegate.openEditProfile,
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: delegate.verified,
                    builder: (_, isVer, _) => ValueListenableBuilder<bool>(
                      valueListenable: delegate.verifying,
                      builder: (_, busy, _) => VynkListRow(
                        icon: isVer
                            ? Icons.verified_rounded
                            : Icons.verified_outlined,
                        iconColor:
                            isVer ? VynkColors.superLike : VynkColors.textSecondary,
                        title: 'Selfie Verification',
                        subtitle: isVer
                            ? 'Verified profile badge is active'
                            : 'Verify with a quick selfie to add trust badge',
                        valueText: isVer ? 'Verified' : null,
                        trailing: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : null,
                        onTap: (isVer || busy) ? null : delegate.verifySelfie,
                      ),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.lock_reset_rounded,
                    title: 'Change Password',
                    subtitle: 'Update your account password',
                    onTap: delegate.openChangePassword,
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // 2. Discovery
              VynkListSection(
                heading: 'Discovery',
                children: [
                  VynkListRow(
                    icon: Icons.tune_rounded,
                    title: 'Discovery Preferences & Location',
                    subtitle: discoverySummary,
                    onTap: () => pushVynkSubpage(
                      context,
                      VynkDiscoverySettingsScreen(delegate: delegate),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // 3. Privacy & Safety
              VynkListSection(
                heading: 'Privacy & Safety',
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable:
                        DeviceSecurityService.instance.globalProtectionEnabled,
                    builder: (_, shieldOn, _) => VynkListRow(
                      icon: Icons.shield_outlined,
                      title: 'Privacy, Security & Safety',
                      subtitle: [
                        user.blindMode ? 'Blind Vibe On' : 'Standard Photos',
                        shieldOn ? 'Screenshot Shield On' : 'Alerts Active',
                      ].join(' · '),
                      onTap: () => pushVynkSubpage(
                        context,
                        VynkPrivacySafetySettingsScreen(delegate: delegate),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // 4. Calling & Media
              VynkListSection(
                heading: 'Calling & Media',
                children: [
                  VynkListRow(
                    icon: Icons.call_outlined,
                    title: 'Voice Calls',
                    subtitle:
                        "Turn off if you don't want incoming voice calls",
                    trailing: VynkTactileToggle(
                      value: user.allowVoiceCalls,
                      semanticLabel: 'Voice Calls',
                      onChanged: (v) =>
                          delegate.updatePreference(allowVoiceCalls: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.videocam_outlined,
                    title: 'Video Calls',
                    subtitle:
                        "Turn off if you don't want incoming video calls",
                    trailing: VynkTactileToggle(
                      value: user.allowVideoCalls,
                      semanticLabel: 'Video Calls',
                      onChanged: (v) =>
                          delegate.updatePreference(allowVideoCalls: v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // 5. Notifications
              VynkListSection(
                heading: 'Notifications',
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable:
                        VynkPushService.instance.osPermissionGranted,
                    builder: (_, osGranted, _) {
                      if (osGranted) return const SizedBox.shrink();
                      return VynkListRow(
                        icon: Icons.notifications_off_outlined,
                        iconColor: VynkColors.nope,
                        title: 'System notifications disabled',
                        subtitle:
                            'Enable Android notifications so messages and calls can ring',
                        trailing: TextButton(
                          onPressed: () =>
                              VynkPushService.instance.requestPermissionAndSync(),
                          child: const Text('Enable'),
                        ),
                      );
                    },
                  ),
                  VynkListRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'Messages',
                    subtitle: 'New chat messages, voice notes, and compliments',
                    trailing: VynkTactileToggle(
                      value: user.notifMessages,
                      semanticLabel: 'Message notifications',
                      onChanged: (v) =>
                          delegate.updatePreference(notifMessages: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.favorite_border_rounded,
                    title: 'Matches & Likes',
                    subtitle: 'New matches, likes, and Super Likes',
                    trailing: VynkTactileToggle(
                      value: user.notifMatchesLikes,
                      semanticLabel: 'Matches and Likes notifications',
                      onChanged: (v) =>
                          delegate.updatePreference(notifMatchesLikes: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.ring_volume_outlined,
                    title: 'Incoming Calls',
                    subtitle: 'Ring and wake when matches call you',
                    trailing: VynkTactileToggle(
                      value: user.notifCalls,
                      semanticLabel: 'Incoming Call notifications',
                      onChanged: (v) =>
                          delegate.updatePreference(notifCalls: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.event_outlined,
                    title: 'Date Reminders & Updates',
                    subtitle: 'Date invites, changes, and meetup alerts',
                    trailing: VynkTactileToggle(
                      value: user.notifDates,
                      semanticLabel: 'Date notifications',
                      onChanged: (v) =>
                          delegate.updatePreference(notifDates: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.visibility_outlined,
                    title: 'Lockscreen Message Previews',
                    subtitle: 'Show message text in background notifications',
                    trailing: VynkTactileToggle(
                      value: user.notifShowPreview,
                      semanticLabel: 'Lockscreen message previews',
                      onChanged: (v) =>
                          delegate.updatePreference(notifShowPreview: v),
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: delegate.quietHours,
                    builder: (_, quietOn, _) => VynkListRow(
                      icon: Icons.bedtime_outlined,
                      title: 'Quiet Hours (11 PM – 8 AM)',
                      subtitle: 'Mute incoming alert sounds overnight',
                      trailing: VynkTactileToggle(
                        value: quietOn,
                        semanticLabel: 'Quiet Hours',
                        onChanged: delegate.setQuietHours,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // 6. Vynk
              VynkListSection(
                heading: 'Vynk',
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: VynkThemeController.instance.isDarkNotifier,
                    builder: (_, isDark, _) => VynkListRow(
                      icon: isDark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      title: 'Light Mode',
                      subtitle: 'Switch between light and dark theme',
                      trailing: VynkTactileToggle(
                        value: !isDark,
                        semanticLabel: 'Light Mode',
                        onChanged: (_) => VynkThemeController.instance.toggle(),
                      ),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.replay_rounded,
                    title: 'Second Look',
                    subtitle: 'Review profiles you previously passed',
                    onTap: delegate.openSecondLook,
                  ),
                  VynkListRow(
                    icon: Icons.bolt_rounded,
                    iconColor: VynkColors.accentLight,
                    title: 'MBTI Chemistry Calculator',
                    subtitle: 'Check compatibility by @username or type',
                    onTap: () => context.push('/calculator'),
                  ),
                  VynkListRow(
                    icon: Icons.insights_rounded,
                    iconColor: VynkColors.accentLight,
                    title: 'Personality Insights & Activity',
                    subtitle: 'Swipe trends & MBTI compatibility spectrum',
                    onTap: () => context.push('/analytics'),
                  ),
                  VynkListRow(
                    icon: Icons.psychology_outlined,
                    title: 'Retake Personality Assessment',
                    subtitle: 'Recalibrate your MBTI profile',
                    onTap: () => context.push('/onboarding'),
                  ),
                  VynkListRow(
                    icon: Icons.ios_share_rounded,
                    title: 'Share Profile & QR Code',
                    subtitle: 'WhatsApp poster, link & QR scanner',
                    onTap: delegate.openShareProfile,
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // 7. Support & About
              VynkListSection(
                heading: 'Support & About',
                children: [
                  VynkListRow(
                    icon: Icons.help_outline_rounded,
                    title: 'Help, Feedback & Legal',
                    subtitle: 'Report a bug, Terms, Privacy & My Data',
                    onTap: () => pushVynkSubpage(
                      context,
                      VynkSupportAboutSettingsScreen(delegate: delegate),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // 8. Account Actions
              VynkListSection(
                heading: 'Account',
                children: [
                  VynkListRow(
                    icon: Icons.logout_rounded,
                    title: 'Log Out',
                    onTap: () => delegate.logout(context),
                  ),
                  VynkListRow(
                    icon: Icons.delete_outline_rounded,
                    title: 'Delete Account',
                    subtitle: 'Permanently remove profile, matches & messages',
                    destructive: true,
                    onTap: () => _openDeleteConfirmSheet(context),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openDeleteConfirmSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Delete Account',
                style: VynkText.screenTitle(ctx),
              ),
              const SizedBox(height: 8),
              Text(
                'This permanently deletes your profile, photos, matches, and chat history. Press and hold below to confirm.',
                style: VynkText.metadata(ctx),
              ),
              const SizedBox(height: 20),
              VynkHoldConfirmButton(
                label: 'Hold to Delete Account',
                holdingLabel: 'Keep holding to delete...',
                confirmedLabel: 'Deleting account...',
                onConfirmed: () {
                  Navigator.of(ctx).pop();
                  delegate.deleteAccount();
                },
              ),
              const SizedBox(height: 8),
              VynkButton(
                label: 'Cancel',
                variant: VynkButtonVariant.text,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VynkDiscoverySettingsScreen extends StatelessWidget {
  final VynkSettingsDelegate delegate;

  const VynkDiscoverySettingsScreen({super.key, required this.delegate});

  static const _quickCities = [
    'Bengaluru',
    'Mumbai',
    'Delhi',
    'Hyderabad',
    'Pune',
    'Chennai',
    'Goa',
  ];

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: VynkBackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        centerTitle: false,
        title: Text('Discovery', style: VynkText.screenTitle(context)),
      ),
      body: ValueListenableBuilder<UserProfile>(
        valueListenable: delegate.user,
        builder: (context, user, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
            children: [
              Text(
                'DATING PREFERENCES',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: VynkColors.surface,
                  borderRadius: BorderRadius.circular(VynkRadii.md),
                  border: Border.all(color: VynkColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Interested In',
                      style: GoogleFonts.outfit(
                        color: VynkColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          ['Everyone', 'Female', 'Male', 'Non-binary'].map((g) {
                        final active = (user.preferredGender ?? 'Everyone')
                                .toLowerCase() ==
                            g.toLowerCase();
                        return VynkScaleTap(
                          onTap: () =>
                              delegate.updatePreference(preferredGender: g),
                          child: AnimatedContainer(
                            duration: VynkMotion.resolve(
                              context,
                              VynkMotion.fast,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? VynkColors.primary
                                  : VynkColors.surfaceLight,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: active
                                    ? VynkColors.primary
                                    : VynkColors.borderSubtle,
                              ),
                            ),
                            child: Text(
                              g,
                              style: GoogleFonts.outfit(
                                color: active
                                    ? Colors.white
                                    : VynkColors.textSecondary,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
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
                            color: VynkColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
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
                        delegate.user.value = _copyUserWith(
                          user,
                          minAge: rv.start.round(),
                          maxAge: rv.end.round() >= 65 ? 99 : rv.end.round(),
                        );
                      },
                      onChangeEnd: (rv) {
                        delegate.updatePreference(
                          minAge: rv.start.round(),
                          maxAge: rv.end.round() >= 65 ? 99 : rv.end.round(),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: VynkSpacing.xxl),

              // Location & Distance
              Text(
                'LOCATION & RADIUS',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: VynkColors.surface,
                  borderRadius: BorderRadius.circular(VynkRadii.md),
                  border: Border.all(color: VynkColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            (user.locationTag ?? '').trim().isNotEmpty
                                ? 'Current city: ${user.locationTag}'
                                : 'Set your city or use GPS for nearby matches',
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              color: VynkColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (user.latitude != null && user.longitude != null)
                          Text(
                            'GPS Active',
                            style: GoogleFonts.outfit(
                              color: VynkColors.success,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<bool>(
                      valueListenable: delegate.detectingLocation,
                      builder: (_, busy, _) => VynkButton(
                        label: busy
                            ? 'Detecting location...'
                            : 'Use Current GPS Location',
                        height: 48,
                        loading: busy,
                        variant: VynkButtonVariant.secondary,
                        icon: Icons.my_location_rounded,
                        onPressed: busy ? null : delegate.detectLocation,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _quickCities.map((city) {
                        final active =
                            (user.locationTag ?? '').toLowerCase() ==
                                city.toLowerCase();
                        return VynkScaleTap(
                          onTap: () => delegate.selectCity(city),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? VynkColors.primary
                                  : VynkColors.surfaceLight,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active
                                    ? VynkColors.primary
                                    : VynkColors.borderSubtle,
                              ),
                            ),
                            child: Text(
                              city,
                              style: GoogleFonts.outfit(
                                color: active
                                    ? Colors.white
                                    : VynkColors.textSecondary,
                                fontSize: 12,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w500,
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
                          'Maximum Distance',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          '${user.maxDistanceKm.clamp(10, 500)} km',
                          style: GoogleFonts.outfit(
                            color: VynkColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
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
                      onChanged: (v) {
                        delegate.user.value = _copyUserWith(
                          user,
                          maxDistanceKm: v.round(),
                        );
                      },
                      onChangeEnd: (v) =>
                          delegate.updatePreference(maxDistanceKm: v.round()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: VynkSpacing.xxl),

              VynkListSection(
                heading: 'Visibility & Controls',
                children: [
                  VynkListRow(
                    icon: Icons.pause_circle_outline_rounded,
                    title: 'Pause Discovery (Incognito)',
                    subtitle: 'Hide your card from Discover temporarily',
                    trailing: VynkTactileToggle(
                      value: user.isPaused,
                      semanticLabel: 'Pause Discovery',
                      onChanged: (v) =>
                          delegate.updatePreference(isPaused: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.photo_camera_front_outlined,
                    title: 'Real Photos Only',
                    subtitle: 'Show only people who uploaded a real photo',
                    trailing: VynkTactileToggle(
                      value: user.onlyRealPhotos,
                      semanticLabel: 'Real Photos Only',
                      onChanged: (v) =>
                          delegate.updatePreference(onlyRealPhotos: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.tune_rounded,
                    title: 'Preferences & Dealbreakers',
                    subtitle: user.dealbreakers.isEmpty
                        ? 'Private preferences & hard dealbreakers'
                        : '${user.dealbreakers.length} active matching rules (private)',
                    onTap: () {
                      showDealbreakersSheet(
                        context,
                        initialDealbreakers: user.dealbreakers,
                        onSave: (updated) async {
                          await delegate.updateDealbreakers?.call(updated);
                        },
                      );
                    },
                  ),
                  VynkListRow(
                    icon: Icons.visibility_off_outlined,
                    title: 'Hide Known People',
                    subtitle: user.hiddenUsernames.isEmpty
                        ? 'Exclude specific @usernames from Discover'
                        : '${user.hiddenUsernames.length} hidden @usernames',
                    onTap: () => delegate.openHiddenUsers(user.hiddenUsernames),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class VynkPrivacySafetySettingsScreen extends StatelessWidget {
  final VynkSettingsDelegate delegate;

  const VynkPrivacySafetySettingsScreen({super.key, required this.delegate});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: VynkBackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        centerTitle: false,
        title: Text('Privacy & Safety', style: VynkText.screenTitle(context)),
      ),
      body: ValueListenableBuilder<UserProfile>(
        valueListenable: delegate.user,
        builder: (context, user, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
            children: [
              VynkListSection(
                heading: 'Profile Visibility',
                children: [
                  VynkListRow(
                    icon: Icons.blur_on_rounded,
                    iconColor: VynkColors.accentLight,
                    title: 'Blind Vibe Mode',
                    subtitle: 'Blur photos until 3+ messages are exchanged',
                    trailing: VynkTactileToggle(
                      value: user.blindMode,
                      semanticLabel: 'Blind Vibe Mode',
                      onChanged: (v) =>
                          delegate.updatePreference(blindMode: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.psychology_alt_outlined,
                    iconColor: VynkColors.accentLight,
                    title: 'Show Personality Type',
                    subtitle: 'Display your MBTI badge on Discover cards',
                    trailing: VynkTactileToggle(
                      value: user.showMbti,
                      semanticLabel: 'Show Personality Type',
                      onChanged: (v) =>
                          delegate.updatePreference(showMbti: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.circle_outlined,
                    title: 'Show Online Status',
                    subtitle: 'Let matches see when you are active now',
                    trailing: VynkTactileToggle(
                      value: user.showOnlineStatus,
                      semanticLabel: 'Show Online Status',
                      onChanged: (v) =>
                          delegate.updatePreference(showOnlineStatus: v),
                    ),
                  ),
                  VynkListRow(
                    icon: Icons.done_all_rounded,
                    title: 'Send Read Receipts',
                    subtitle: 'Show read status when you view messages',
                    trailing: VynkTactileToggle(
                      value: user.sendReadReceipts,
                      semanticLabel: 'Send Read Receipts',
                      onChanged: (v) =>
                          delegate.updatePreference(sendReadReceipts: v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              VynkListSection(
                heading: 'Device & Screen Protection',
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable:
                        DeviceSecurityService.instance.globalProtectionEnabled,
                    builder: (_, protected, _) => VynkListRow(
                      icon: Icons.phonelink_lock_rounded,
                      title: 'Block Screenshots (FLAG_SECURE)',
                      subtitle:
                          'Prevent screenshots & screen recording on Android (View-Once is always protected)',
                      trailing: VynkTactileToggle(
                        value: protected,
                        semanticLabel: 'Block Screenshots (FLAG_SECURE)',
                        onChanged: (v) =>
                            DeviceSecurityService.instance.setGlobalProtection(v),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable:
                        DeviceSecurityService.instance.biometricLockEnabled,
                    builder: (_, bioEnabled, _) => VynkListRow(
                      icon: Icons.fingerprint_rounded,
                      title: 'App Biometric Lock',
                      subtitle:
                          'Require fingerprint, face, or PIN when opening Vynk',
                      trailing: VynkTactileToggle(
                        value: bioEnabled,
                        semanticLabel: 'App Biometric Lock',
                        onChanged: (v) => DeviceSecurityService.instance
                            .setBiometricLockEnabled(v),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: DeviceSecurityService
                        .instance.screenshotDetectionEnabled,
                    builder: (_, detectOn, _) => VynkListRow(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Screenshot Alerts & Watermark',
                      subtitle:
                          'Log screenshot events and watermark private galleries',
                      trailing: VynkTactileToggle(
                        value: detectOn,
                        semanticLabel: 'Screenshot Alerts & Watermark',
                        onChanged: (v) => DeviceSecurityService.instance
                            .setScreenshotDetectionEnabled(v),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<List<String>>(
                    valueListenable:
                        DeviceSecurityService.instance.screenshotLogs,
                    builder: (_, logs, _) => VynkListRow(
                      icon: Icons.history_rounded,
                      title: 'Screenshot Activity Log',
                      subtitle: logs.isEmpty
                          ? 'No screenshot events recorded'
                          : '${logs.length} recent event${logs.length == 1 ? '' : 's'}',
                      onTap: logs.isEmpty
                          ? null
                          : () => delegate.openScreenshotLogs(logs),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VynkSpacing.xxl),

              VynkListSection(
                heading: 'Safety Tools',
                children: [
                  VynkListRow(
                    icon: Icons.shield_outlined,
                    iconColor: VynkColors.success,
                    title: 'Trusted Safety Contact',
                    subtitle:
                        '1-tap Date Check-in alerts via WhatsApp or SMS',
                    onTap: delegate.openTrustedContact,
                  ),
                  VynkListRow(
                    icon: Icons.block_rounded,
                    iconColor: VynkColors.nope,
                    title: 'Blocked Accounts',
                    subtitle: 'View and unblock people you previously blocked',
                    onTap: delegate.openBlockedUsers,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class VynkSupportAboutSettingsScreen extends StatelessWidget {
  final VynkSettingsDelegate delegate;

  const VynkSupportAboutSettingsScreen({super.key, required this.delegate});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: VynkBackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        centerTitle: false,
        title: Text('Help & Legal', style: VynkText.screenTitle(context)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
        children: [
          VynkListSection(
            heading: 'Support',
            children: [
              ValueListenableBuilder<bool>(
                valueListenable:
                    DeviceSecurityService.instance.shakeReportEnabled,
                builder: (_, shakeOn, _) => VynkListRow(
                  icon: Icons.vibration_rounded,
                  title: 'Shake to Report Issue',
                  subtitle:
                      'Shake your phone anywhere in Vynk to send feedback',
                  trailing: VynkTactileToggle(
                    value: shakeOn,
                    semanticLabel: 'Shake to Report Issue',
                    onChanged: (v) =>
                        DeviceSecurityService.instance.setShakeReportEnabled(v),
                  ),
                ),
              ),
              VynkListRow(
                icon: Icons.explore_outlined,
                title: 'Take the Vynk Tour',
                subtitle: 'Replay the quick interactive walkthrough',
                onTap: delegate.replayProductTour,
              ),
              VynkListRow(
                icon: Icons.bug_report_outlined,
                title: 'Send Feedback / Report Bug',
                subtitle: 'Share ideas or issues straight with the Vynk team',
                onTap: delegate.openFeedback,
              ),
            ],
          ),
          const SizedBox(height: VynkSpacing.xxl),
          VynkListSection(
            heading: 'Legal & Your Data',
            children: [
              VynkListRow(
                icon: Icons.description_outlined,
                title: 'Terms of Service',
                onTap: () => showLegalCenterSheet(
                  context,
                  initialDocId: 'terms',
                  showDataExport: true,
                ),
              ),
              VynkListRow(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                onTap: () => showLegalCenterSheet(
                  context,
                  initialDocId: 'privacy',
                  showDataExport: true,
                ),
              ),
              VynkListRow(
                icon: Icons.health_and_safety_outlined,
                title: 'Community Safety Guidelines',
                onTap: () => showLegalCenterSheet(
                  context,
                  initialDocId: 'safety',
                  showDataExport: true,
                ),
              ),
              VynkListRow(
                icon: Icons.gavel_rounded,
                title: 'Legal Center & Data Export',
                subtitle: 'View policies or download your account data',
                onTap: () => showLegalCenterSheet(
                  context,
                  showDataExport: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

UserProfile _copyUserWith(
  UserProfile u, {
  int? minAge,
  int? maxAge,
  int? maxDistanceKm,
}) {
  return UserProfile(
    id: u.id,
    firstName: u.firstName,
    lastName: u.lastName,
    username: u.username,
    age: u.age,
    gender: u.gender,
    bio: u.bio,
    interests: u.interests,
    mbti: u.mbti,
    confidence: u.confidence,
    photoVersion: u.photoVersion,
    photos: u.photos,
    preferredGender: u.preferredGender,
    minAge: minAge ?? u.minAge,
    maxAge: maxAge ?? u.maxAge,
    onlyRealPhotos: u.onlyRealPhotos,
    moodTag: u.moodTag,
    anthem: u.anthem,
    locationTag: u.locationTag,
    latitude: u.latitude,
    longitude: u.longitude,
    maxDistanceKm: maxDistanceKm ?? u.maxDistanceKm,
    prompts: u.prompts,
    blindMode: u.blindMode,
    isPaused: u.isPaused,
    isVerified: u.isVerified,
    lastActiveAt: u.lastActiveAt,
    allowVoiceCalls: u.allowVoiceCalls,
    allowVideoCalls: u.allowVideoCalls,
    intent: u.intent,
    work: u.work,
    hometown: u.hometown,
    heightCm: u.heightCm,
    languages: u.languages,
    voiceBioId: u.voiceBioId,
    photoCaptions: u.photoCaptions,
    showOnlineStatus: u.showOnlineStatus,
    sendReadReceipts: u.sendReadReceipts,
    showMbti: u.showMbti,
    hiddenUsernames: u.hiddenUsernames,
    valuesLifestyle: u.valuesLifestyle,
    dealbreakers: u.dealbreakers,
    tourState: u.tourState,
    profileCompletion: u.profileCompletion,
    notifMessages: u.notifMessages,
    notifMatchesLikes: u.notifMatchesLikes,
    notifCalls: u.notifCalls,
    notifDates: u.notifDates,
    notifShowPreview: u.notifShowPreview,
  );
}
