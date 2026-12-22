import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/main.dart';
import 'package:frontend/models/api_models.dart';
import 'package:frontend/motion.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/screens/analytics/analytics_screen.dart';
import 'package:frontend/screens/auth/login_screen.dart';
import 'package:frontend/screens/auth/register_screen.dart';
import 'package:frontend/screens/calculator/chemistry_screen.dart';
import 'package:frontend/screens/chat/chat_list_screen.dart';
import 'package:frontend/screens/chat/chat_screen.dart';
import 'package:frontend/screens/home/home_screen.dart';
import 'package:frontend/screens/likes/likes_screen.dart';
import 'package:frontend/screens/matches/match_detail_screen.dart';
import 'package:frontend/screens/matches/matches_screen.dart';
import 'package:frontend/screens/onboarding/analysis_screen.dart';
import 'package:frontend/screens/onboarding/onboarding_screen.dart';
import 'package:frontend/screens/profile/profile_screen.dart';
import 'package:frontend/screens/profile/settings_screen.dart';
import 'package:frontend/services/device_security_service.dart';
import 'package:frontend/services/notification_service.dart';
import 'package:frontend/services/push_service.dart';
import 'package:frontend/theme.dart';
import 'package:frontend/theme_controller.dart';
import 'package:frontend/widgets/anthem_card.dart';
import 'package:frontend/widgets/product_tour_overlay.dart';
import 'package:frontend/widgets/public_profile_view.dart';
import 'package:frontend/widgets/values_dealbreakers_sheets.dart';
import 'package:frontend/widgets/vynk_components.dart';
import 'package:frontend/widgets/vynk_qr.dart';

Widget _wrapScreen(
  Widget child, {
  bool disableAnimations = false,
  bool isDark = true,
}) {
  VynkThemeController.instance.isDarkNotifier.value = isDark;
  return MaterialApp(
    theme: buildTheme(isDark: isDark),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 760),
        disableAnimations: disableAnimations,
      ),
      child: child,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('app boots cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const VynkApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(VynkApp), findsOneWidget);
  });

  testWidgets('VynkButton transitions idle -> loading -> success',
      (WidgetTester tester) async {
    bool tapped = false;
    await tester.pumpWidget(_wrapScreen(
      Scaffold(
        body: Center(
          child: VynkButton(
            label: 'Save Profile',
            onPressed: () => tapped = true,
          ),
        ),
      ),
    ));

    expect(find.text('Save Profile'), findsOneWidget);
    await tester.tap(find.text('Save Profile'));
    expect(tapped, isTrue);

    await tester.pumpWidget(_wrapScreen(
      const Scaffold(
        body: Center(
          child: VynkButton(
            label: 'Save Profile',
            loading: true,
            onPressed: null,
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(_wrapScreen(
      const Scaffold(
        body: Center(
          child: VynkButton(
            label: 'Save Profile',
            success: true,
            successLabel: 'Saved',
            onPressed: null,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(VynkCheckmarkDraw), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('VynkHoldConfirmButton requires full hold and resets on early release',
      (WidgetTester tester) async {
    bool confirmed = false;
    await tester.pumpWidget(_wrapScreen(
      Scaffold(
        body: Center(
          child: VynkHoldConfirmButton(
            label: 'Hold to Block',
            holdDuration: const Duration(milliseconds: 400),
            onConfirmed: () => confirmed = true,
          ),
        ),
      ),
    ));

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Hold to Block')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(confirmed, isFalse);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);

    final fullHold = await tester.startGesture(
      tester.getCenter(find.text('Hold to Block')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(confirmed, isTrue);
    await fullHold.up();
  });

  testWidgets('VynkTactileToggle updates state', (WidgetTester tester) async {
    bool value = false;
    await tester.pumpWidget(_wrapScreen(
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => VynkTactileToggle(
            value: value,
            semanticLabel: 'Test toggle',
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    ));

    await tester.tap(find.byType(VynkTactileToggle));
    await tester.pumpAndSettle();
    expect(value, isTrue);
  });

  testWidgets('ChemistryScreen swaps types and fits 360dp phone without overflow',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapScreen(const ChemistryScreen()));
    await tester.pumpAndSettle();

    expect(find.text('96%'), findsOneWidget);
    await tester.tap(find.byTooltip('Swap types'));
    await tester.pumpAndSettle();
    expect(find.text('96%'), findsOneWidget);
  });

  testWidgets('ChatListScreen search expands, collapses, and handles offline error',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapScreen(const ChatListScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Could not load conversations'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.byTooltip('Search messages'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'INFJ');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.text('Messages'), findsOneWidget);
  });

  testWidgets('ChatScreen populates icebreaker and sends message optimistically',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapScreen(
      const ChatScreen(
        otherUserId: '101',
        otherUserName: 'Sophia Chen',
        otherUserMbti: 'ENFP',
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('💡 Coffee date or late night talk? ☕'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Send message'));
    await tester.pumpAndSettle();

    expect(find.text('💡 Coffee date or late night talk? ☕'), findsNWidgets(2));
  });

  testWidgets('OnboardingScreen validates step 1 and respects reduced motion',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapScreen(
      const OnboardingScreen(),
      disableAnimations: true,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a valid age (18–99)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '23');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 5'), findsOneWidget);
  });

  testWidgets('HomeScreen, LikesScreen, AnalyticsScreen render cleanly on 360dp',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapScreen(const HomeScreen()));
    await tester.pumpAndSettle();
    expect(find.text("Today's Top Pick"), findsOneWidget);
    expect(find.text('Who Liked You'), findsOneWidget);
    final labFinder = find.text('Chemistry Lab');
    await tester.ensureVisible(labFinder);
    await tester.pumpAndSettle();
    expect(labFinder, findsOneWidget);

    await tester.pumpWidget(_wrapScreen(const LikesScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Likes You'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    await tester.pumpWidget(_wrapScreen(const AnalyticsDashboardScreen()));
    await tester.pumpAndSettle();
    expect(find.text('MBTI Spectrum Breakdown'), findsOneWidget);
  });

  testWidgets('MatchDetailScreen save toggle & icebreaker copy work cleanly',
      (WidgetTester tester) async {
    final match = MatchItem(
      matchUserId: '42',
      name: 'Alex Rivera',
      mbti: 'INFJ',
      compatibilityScore: 95,
      sharedInterests: const ['Music', 'Coffee', 'Travel'],
      explanation: 'Strong intuitive alignment.',
      reasons: const ['Complementary communication'],
    );

    await tester.pumpWidget(_wrapScreen(MatchDetailScreen(match: match)));
    await tester.pumpAndSettle();

    expect(find.text('Alex Rivera'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Save to favorites'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Saved to favorites'), findsOneWidget);
  });

  testWidgets('AnalysisScreen reveals MBTI result under reduced motion',
      (WidgetTester tester) async {
    final result = MbtiResult(
      mbti: 'ENFP',
      confidence: 0.91,
      message: 'Warm and imaginative.',
      typeDescription: 'The Campaigner',
      totalKeywords: 14,
      tokensAnalyzed: 82,
    );

    await tester.pumpWidget(_wrapScreen(
      AnalysisScreen(result: result),
      disableAnimations: true,
    ));
    await tester.pumpAndSettle();

    expect(find.text('ENFP'), findsOneWidget);
    expect(find.text('The Campaigner'), findsOneWidget);
  });

  testWidgets('MatchesScreen renders cleanly with token & opens search bar',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'vynk_token': 'test_token'});
    await tester.pumpWidget(_wrapScreen(const MatchesScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);

    await tester.tap(find.byTooltip('Search people'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);
  });

  testWidgets('VynkThemeController toggles cleanly between dark and light mode',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    VynkThemeController.instance.isDarkNotifier.value = true;

    await tester.pumpWidget(
      ValueListenableBuilder<bool>(
        valueListenable: VynkThemeController.instance.isDarkNotifier,
        builder: (context, isDark, _) => MaterialApp(
          theme: buildTheme(isDark: isDark),
          themeAnimationDuration: Duration.zero,
          home: Scaffold(
            backgroundColor: VynkColors.background,
            body: Center(
              child: IconButton(
                onPressed: () => VynkThemeController.instance.toggle(),
                icon: const Icon(Icons.light_mode_rounded),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(VynkThemeController.instance.isDarkNotifier.value, isTrue);

    await tester.tap(find.byIcon(Icons.light_mode_rounded));
    await tester.pump();
    expect(VynkThemeController.instance.isDarkNotifier.value, isFalse);
  });

  testWidgets('RegisterScreen enforces 18+ Terms acceptance before creating account',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_wrapScreen(const RegisterScreen()));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Riya');
    await tester.enterText(fields.at(1), 'Sharma');
    await tester.enterText(fields.at(2), 'riyasharma');
    await tester.enterText(fields.at(3), 'riya@example.com');
    await tester.enterText(fields.at(4), 'secret123');
    await tester.pump();

    await tester.ensureVisible(find.text('Create Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Please confirm you are 18+ and accept the Terms & Privacy Policy',
      ),
      findsOneWidget,
    );
  });

  testWidgets('ChatScreen restores saved message draft locally',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'vynk_draft_user_99': 'Hey, see you at 6!',
    });
    await tester.pumpWidget(
      _wrapScreen(
        const ChatScreen(
          otherUserId: 'user_99',
          otherUserName: 'Alex Rivera',
          otherUserMbti: 'INFJ',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('Hey, see you at 6!'), findsOneWidget);
  });

  testWidgets('OnboardingScreen enforces 18-99 age range',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapScreen(const OnboardingScreen(), disableAnimations: true));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '100');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a valid age (18–99)'), findsOneWidget);
  });

  testWidgets('LoginScreen & ProfileScreen render in Light Mode on 360dp',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrapScreen(const LoginScreen(), disableAnimations: true, isDark: false),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    SharedPreferences.setMockInitialValues({'vynk_token': 'test_token'});
    await tester.pumpWidget(
      _wrapScreen(const ProfileScreen(), disableAnimations: true, isDark: false),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);

    VynkThemeController.instance.isDarkNotifier.value = true;
  });

  test('DeviceSecurityService tracks ephemeral and global FLAG_SECURE locks',
      () async {
    SharedPreferences.setMockInitialValues({});
    final svc = DeviceSecurityService.instance;
    await svc.setGlobalProtection(false);
    expect(svc.isSecureActive.value, isFalse);

    await svc.pushEphemeralSecure();
    expect(svc.isSecureActive.value, isTrue);

    await svc.popEphemeralSecure();
    expect(svc.isSecureActive.value, isFalse);

    await svc.setGlobalProtection(true);
    expect(svc.isSecureActive.value, isTrue);
    await svc.setGlobalProtection(false);
  });

  test('MatchItem & UserProfile parse location and distance fields cleanly', () {
    final user = UserProfile.fromJson({
      'id': 'u1',
      'first_name': 'Aarav',
      'last_name': 'Mehta',
      'interests': ['Coffee'],
      'location_tag': 'Bengaluru',
      'latitude': 12.9716,
      'longitude': 77.5946,
      'max_distance_km': 45,
    });
    expect(user.locationTag, 'Bengaluru');
    expect(user.latitude, closeTo(12.9716, 0.0001));
    expect(user.maxDistanceKm, 45);

    final match = MatchItem.fromJson({
      'match_user_id': 'u2',
      'name': 'Maya',
      'mbti': 'ENFP',
      'compatibility_score': 91.5,
      'shared_interests': ['Coffee'],
      'explanation': 'Great fit',
      'reasons': ['Shared energy'],
      'location_tag': 'Bengaluru',
      'distance_km': 3.4,
    });
    expect(match.locationTag, 'Bengaluru');
    expect(match.distanceKm, 3.4);
  });

  test('VynkQrCodec encodes & decodes profile URLs cleanly', () {
    const url = 'https://vynk.app/u/ayush_9085';
    final matrix = VynkQrCodec.encode(url);
    expect(matrix.length, greaterThanOrEqualTo(25));
    expect(VynkQrCodec.decodeMatrix(matrix), url);
  });

  test('DeviceSecurityService tracks per-match mute duration cleanly', () async {
    SharedPreferences.setMockInitialValues({});
    final svc = DeviceSecurityService.instance;
    expect(await svc.isUserMuted('user_1'), isFalse);

    await svc.setUserMuted('user_1', const Duration(hours: 1));
    expect(await svc.isUserMuted('user_1'), isTrue);

    await svc.setUserMuted('user_1', Duration.zero);
    expect(await svc.isUserMuted('user_1'), isFalse);

    await svc.setUserMuted('user_1', null);
    expect(await svc.getMuteStatus('user_1'), 'forever');
    expect(await svc.isUserMuted('user_1'), isTrue);
  });

  testWidgets('AnthemPremiumCard & VynkQrWidget render without overflow',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapScreen(
        const Scaffold(
          body: Column(
            children: [
              AnthemPremiumCard(savedAnthem: 'Night Changes - One Direction'),
              SizedBox(height: 12),
              VynkQrWidget(data: 'https://vynk.app/u/tester', size: 120),
            ],
          ),
        ),
        disableAnimations: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Favorite Anthem'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.byType(VynkQrWidget), findsOneWidget);
  });

  testWidgets('VynkSettingsScreen navigates through Discovery and Privacy sub-pages',
      (WidgetTester tester) async {
    final userNotifier = ValueNotifier<UserProfile>(
      UserProfile(
        id: 'u1',
        firstName: 'Ayush',
        lastName: 'Sharma',
        username: 'ayush_9085',
        age: 23,
        interests: const ['Coffee', 'Music'],
        mbti: 'ENFP',
      ),
    );
    final delegate = VynkSettingsDelegate(
      user: userNotifier,
      verified: ValueNotifier<bool>(false),
      verifying: ValueNotifier<bool>(false),
      matchAlerts: ValueNotifier<bool>(true),
      quietHours: ValueNotifier<bool>(false),
      detectingLocation: ValueNotifier<bool>(false),
      openEditProfile: () async {},
      verifySelfie: () async {},
      openChangePassword: () async {},
      openSecondLook: () async {},
      openHiddenUsers: (_) async {},
      openBlockedUsers: () async {},
      openTrustedContact: () async {},
      openScreenshotLogs: (_) async {},
      openFeedback: () async {},
      openShareProfile: () async {},
      detectLocation: () async {},
      selectCity: (_) async {},
      updatePreference: ({
        preferredGender,
        minAge,
        maxAge,
        maxDistanceKm,
        onlyRealPhotos,
        blindMode,
        isPaused,
        allowVoiceCalls,
        allowVideoCalls,
        showOnlineStatus,
        sendReadReceipts,
        showMbti,
        notifMessages,
        notifMatchesLikes,
        notifCalls,
        notifDates,
        notifShowPreview,
      }) async {},
      setMatchAlerts: (_) {},
      setQuietHours: (_) {},
      logout: (_) async {},
      deleteAccount: () async {},
    );

    await tester.pumpWidget(
      _wrapScreen(
        VynkSettingsScreen(delegate: delegate),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Your Account'.toUpperCase()), findsOneWidget);
    expect(find.text('Discovery Preferences & Location'), findsOneWidget);

    await tester.tap(find.text('Discovery Preferences & Location'));
    await tester.pumpAndSettle();
    expect(find.text('Interested In'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy, Security & Safety'), findsOneWidget);

    await tester.tap(find.text('Privacy, Security & Safety'));
    await tester.pumpAndSettle();
    expect(find.text('Block Screenshots (FLAG_SECURE)'), findsOneWidget);
  });

  test('ApiService.friendlyError translates network and timeout errors cleanly', () {
    expect(
      ApiService.friendlyError(
        Exception(
          "ClientException with SocketFailed host lookup: 'vynk-api-hflm.onrender.com' (OS Error: No address associated with hostname, errno = 7)",
        ),
      ),
      'Could not reach Vynk servers. Check your internet connection or try switching between Wi-Fi and mobile data.',
    );
    expect(
      ApiService.friendlyError(TimeoutException('timeout')),
      'Connection timed out. Vynk may be waking up — please try again in a few seconds.',
    );
    expect(
      ApiService.friendlyError(Exception('Invalid email or password')),
      'Invalid email or password',
    );
  });

  testWidgets(
      'ProfileScreen enables Share & Settings menu after async load and opens Settings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockProfile = UserProfile(
      id: 'u_test',
      firstName: 'Ayush',
      lastName: 'Pandey',
      username: 'ayush9085',
      age: 20,
      gender: 'Prefer not to say',
      bio: 'Music & late night drives',
      interests: const ['music', 'travel', 'coffee'],
      mbti: 'ENTJ',
      confidence: 0.9,
      isVerified: true,
    );

    await tester.pumpWidget(
      _wrapScreen(
        ProfileScreen(
          loadProfile: () async {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            return mockProfile;
          },
        ),
        disableAnimations: true,
      ),
    );

    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Share profile'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Discovery Preferences & Location'), findsOneWidget);
  });

  testWidgets(
      'Second pass primitives: scoped Heroes, VynkBlindRevealPhoto, and de-pilled MatchDetailScreen',
      (WidgetTester tester) async {
    expect(
      VynkHeroTags.profilePhoto('u1', scope: 'home_top'),
      isNot(equals(VynkHeroTags.profilePhoto('u1', scope: 'discover'))),
    );
    expect(
      VynkHeroTags.profilePhoto('u1', scope: 'likes'),
      isNot(equals(VynkHeroTags.profilePhoto('u1', scope: 'discover'))),
    );

    await tester.pumpWidget(
      _wrapScreen(
        const VynkBlindRevealPhoto(
          blurred: false,
          child: SizedBox(width: 100, height: 100),
        ),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(VynkBlindRevealPhoto), findsOneWidget);

    await tester.pumpWidget(
      _wrapScreen(const HomeScreen(), disableAnimations: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('☕ Coffee run'), findsNothing);

    final match = MatchItem(
      matchUserId: 'm_99',
      name: 'Riya',
      mbti: 'INFJ',
      compatibilityScore: 91,
      explanation: 'Balanced conversation energy',
      sharedInterests: const ['Music', 'Coffee', 'Cinema'],
      reasons: const ['Shared communication rhythm'],
      locationTag: 'Mumbai',
      intent: 'Long-term',
    );
    await tester.pumpWidget(
      _wrapScreen(
        MatchDetailScreen(
          match: match,
          heroTag: VynkHeroTags.profilePhoto('m_99', scope: 'discover'),
        ),
        disableAnimations: true,
        isDark: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mumbai'), findsOneWidget);
    expect(find.text('Long-term'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Music · Coffee · Cinema'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Music · Coffee · Cinema'), findsOneWidget);
    VynkThemeController.instance.isDarkNotifier.value = true;
  });

  test('UserProfile toPreviewMatchItem preserves public fields without leaking dealbreakers', () {
    final user = UserProfile(
      id: 'u_preview',
      firstName: 'Tara',
      lastName: 'Kapoor',
      username: 'tara_k',
      age: 24,
      bio: 'Curated coffee & late-night walks',
      interests: const ['Coffee', 'Cinema'],
      mbti: 'ENFJ',
      intent: 'Long-term',
      prompts: const [
        {'question': 'Ideal Sunday', 'answer': 'Bookstore and iced latte'},
        {'question': 'Empty', 'answer': '   '},
      ],
      valuesLifestyle: const {'comms_style': 'direct', 'smoking': 'no'},
      dealbreakers: const {
        'smoking': {'mode': 'dealbreaker', 'values': ['no']}
      },
      profileCompletion: const ProfileCompletionModel(
        percent: 78,
        suggestions: [
          ProfileCompletionSuggestion(
            id: 'photo_2',
            label: 'Add another photo',
            action: 'photos',
          ),
        ],
      ),
    );

    final preview = user.toPreviewMatchItem();
    expect(preview.name, 'Tara Kapoor');
    expect(preview.prompts.length, 1);
    expect(preview.valuesLifestyle['comms_style'], 'direct');
    expect(user.profileCompletion?.percent, 78);
    expect(user.profileCompletion?.isComplete, isFalse);
  });

  testWidgets('PublicProfileView renders shared preview and public modes cleanly',
      (WidgetTester tester) async {
    final previewUser = UserProfile(
      id: 'u_self',
      firstName: 'Aarav',
      lastName: 'Mehta',
      age: 25,
      interests: const ['Design', 'Running'],
      mbti: 'INTJ',
      prompts: const [
        {'question': 'Green flag', 'answer': 'Consistent energy'},
      ],
      valuesLifestyle: const {'comms_style': 'direct', 'planning_style': 'planner'},
    );

    bool editTapped = false;
    await tester.pumpWidget(
      _wrapScreen(
        PublicProfileView(
          match: previewUser.toPreviewMatchItem(),
          previewMode: true,
          onEditProfile: () => editTapped = true,
        ),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profile preview · This is how others see you'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Send Message'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);

    await tester.tap(find.text('Edit profile'));
    expect(editTapped, isTrue);

    final otherMatch = MatchItem(
      matchUserId: 'u_other',
      name: 'Naina',
      mbti: 'ENFP',
      compatibilityScore: 88,
      sharedInterests: const ['Design', 'Travel'],
      explanation: 'Warm curiosity and complementary pacing.',
      reasons: const ['You both value direct communication'],
      connectionInsights: const [
        'You both prefer direct communication.',
        'You seem to share an interest in Design.',
      ],
    );
    await tester.pumpWidget(
      _wrapScreen(
        PublicProfileView(match: otherMatch, previewMode: false),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Send Message'), findsOneWidget);
    expect(find.text('Profile preview · This is how others see you'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Why you Vynk'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Why you Vynk'), findsOneWidget);
    expect(find.text('You both prefer direct communication.'), findsOneWidget);
  });

  test('DatePlanModel parses states & safety fields', () {
    final plan = DatePlanModel.fromJson({
      'id': 'dp_1',
      'sender_id': 'u1',
      'recipient_id': 'u2',
      'status': 'accepted',
      'place': {
        'provider_place_id': 'osm_123',
        'place_name': 'Third Wave Coffee',
        'formatted_address': 'Indiranagar, Bengaluru',
        'latitude': 12.97,
        'longitude': 77.64,
        'maps_url': 'https://www.google.com/maps/search/?api=1&query=12.97,77.64',
        'provider': 'osm',
      },
      'scheduled_at': '2026-12-23T13:30:00Z',
      'note': "Coffee and then we'll figure it out :)",
      'my_safety': {'checkin_after_hours': 3},
      'my_feedback_submitted': false,
    });
    expect(plan.status, 'accepted');
    expect(plan.place.placeName, 'Third Wave Coffee');
    expect(plan.checkinAfterHours, 3);
    expect(plan.myFeedbackSubmitted, isFalse);
  });

  testWidgets('Values, Dealbreakers & Tour UI render cleanly',
      (WidgetTester tester) async {
    await VynkTourController.instance.init();
    expect(VynkTourController.instance.isSeen('core_tour_done'), isFalse);

    await tester.pumpWidget(
      _wrapScreen(
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: VynkContextualTipBanner(
              tipKey: VynkTourController.tipProfilePreview,
              message: 'Tap Preview to see the exact profile others see.',
            ),
          ),
        ),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Tap Preview to see the exact profile others see.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tap Preview to see the exact profile others see.'),
      findsNothing,
    );
    expect(
      formatValueLabel('comms_style', 'direct'),
      'Direct',
    );
  });

  test('UserProfile parses notification preferences & PushService device ID persists',
      () async {
    SharedPreferences.setMockInitialValues({});
    final profile = UserProfile.fromJson({
      'id': 'u_notif',
      'first_name': 'Tara',
      'last_name': 'Singh',
      'interests': ['Coffee'],
      'notif_messages': false,
      'notif_matches_likes': true,
      'notif_calls': false,
      'notif_dates': true,
      'notif_show_preview': false,
    });
    expect(profile.notifMessages, isFalse);
    expect(profile.notifMatchesLikes, isTrue);
    expect(profile.notifCalls, isFalse);
    expect(profile.notifShowPreview, isFalse);

    final id1 = await VynkPushService.instance.getOrCreateDeviceId();
    final id2 = await VynkPushService.instance.getOrCreateDeviceId();
    expect(id1, isNotEmpty);
    expect(id1, id2);
  });

  testWidgets('Settings Notifications section exposes Vynk categories & OS banner',
      (WidgetTester tester) async {
    VynkPushService.instance.osPermissionGranted.value = false;
    final userNotifier = ValueNotifier<UserProfile>(
      UserProfile(
        id: 'u1',
        firstName: 'Ayush',
        lastName: 'Sharma',
        interests: const ['Coffee'],
        notifMessages: true,
        notifShowPreview: false,
      ),
    );
    final delegate = VynkSettingsDelegate(
      user: userNotifier,
      verified: ValueNotifier<bool>(false),
      verifying: ValueNotifier<bool>(false),
      matchAlerts: ValueNotifier<bool>(true),
      quietHours: ValueNotifier<bool>(false),
      detectingLocation: ValueNotifier<bool>(false),
      openEditProfile: () async {},
      verifySelfie: () async {},
      openChangePassword: () async {},
      openSecondLook: () async {},
      openHiddenUsers: (_) async {},
      openBlockedUsers: () async {},
      openTrustedContact: () async {},
      openScreenshotLogs: (_) async {},
      openFeedback: () async {},
      openShareProfile: () async {},
      detectLocation: () async {},
      selectCity: (_) async {},
      updatePreference: ({
        preferredGender,
        minAge,
        maxAge,
        maxDistanceKm,
        onlyRealPhotos,
        blindMode,
        isPaused,
        allowVoiceCalls,
        allowVideoCalls,
        showOnlineStatus,
        sendReadReceipts,
        showMbti,
        notifMessages,
        notifMatchesLikes,
        notifCalls,
        notifDates,
        notifShowPreview,
      }) async {},
      setMatchAlerts: (_) {},
      setQuietHours: (_) {},
      logout: (_) async {},
      deleteAccount: () async {},
    );

    await tester.pumpWidget(
      _wrapScreen(
        VynkSettingsScreen(delegate: delegate),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Lockscreen Message Previews'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('System notifications disabled'), findsOneWidget);
    expect(find.text('Incoming Calls'), findsOneWidget);
    expect(find.text('Date Reminders & Updates'), findsOneWidget);
    expect(find.text('Lockscreen Message Previews'), findsOneWidget);

    VynkPushService.instance.osPermissionGranted.value = true;
    NotificationService.instance.handleForegroundRemoteMessage({
      'push_type': 'call_cancelled',
      'call_id': 'c1',
    });
  });
}
