import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/api_models.dart';

class ApiService {
  static const _tokenKey = 'vynk_token';
  static const _userIdKey = 'vynk_user_id';
  static final List<void Function()> _logoutListeners = [];
  static final List<Future<void> Function()> _preLogoutHooks = [];

  static void addLogoutListener(void Function() listener) {
    if (!_logoutListeners.contains(listener)) {
      _logoutListeners.add(listener);
    }
  }

  static void addPreLogoutHook(Future<void> Function() hook) {
    if (!_preLogoutHooks.contains(hook)) {
      _preLogoutHooks.add(hook);
    }
  }

  static const _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    return 'https://vynk-api-hflm.onrender.com';
  }

  Future<void> saveAuth(AuthResponse auth) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, auth.accessToken);
    await prefs.setString(_userIdKey, auth.userId);
  }

  Future<void> logout() async {
    for (final hook in List<Future<void> Function()>.from(_preLogoutHooks)) {
      try {
        await hook().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    for (final cb in List<void Function()>.from(_logoutListeners)) {
      try {
        cb();
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);
  }

  Future<String?> token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<String?> userId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userIdKey);
  }

  Future<bool> isAuthenticated() async {
    return (await token()) != null;
  }

  Future<Map<String, String>> _authHeaders() async {
    final t = await token();
    return {
      if (t != null) 'Authorization': 'Bearer $t',
      'Content-Type': 'application/json',
    };
  }

  // ── Auth ──

  static const Duration _authTimeout = Duration(seconds: 45);

  static bool _isTransientNetworkError(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('socket') ||
        msg.contains('clientexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection reset') ||
        msg.contains('connection abort') ||
        msg.contains('network is unreachable') ||
        msg.contains('handshake');
  }

  static String friendlyError(Object error) {
    if (error is TimeoutException) {
      return 'Connection timed out. Vynk may be waking up — please try again in a few seconds.';
    }
    final raw = error.toString().replaceAll('Exception: ', '').trim();
    final lower = raw.toLowerCase();
    if (lower.contains('failed host lookup') ||
        lower.contains('socketfailed host lookup') ||
        lower.contains('no address associated with hostname') ||
        lower.contains('errno = 7') ||
        lower.contains('err_name_not_resolved')) {
      return 'Could not reach Vynk servers. Check your internet connection or try switching between Wi-Fi and mobile data.';
    }
    if (lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('connection reset') ||
        lower.contains('connection refused') ||
        lower.contains('connection closed') ||
        lower.contains('network is unreachable') ||
        lower.contains('handshakeexception') ||
        lower.contains('failed to fetch') ||
        lower.contains('xmlhttprequest error')) {
      return 'Network error while connecting to Vynk. Please check your connection and try again.';
    }
    return raw.isEmpty ? 'Something went wrong. Please try again.' : raw;
  }

  Future<http.Response> _postWithRetry(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await http
            .post(uri, headers: headers, body: body)
            .timeout(_authTimeout);
      } catch (e) {
        if (attempt == 0 && _isTransientNetworkError(e)) {
          await Future<void>.delayed(const Duration(milliseconds: 600));
          continue;
        }
        rethrow;
      }
    }
    throw Exception('Unable to connect to Vynk servers.');
  }

  Future<AuthResponse> register({
    required String email,
    required String firstName,
    required String lastName,
    String? username,
    required String password,
    bool termsAccepted = true,
    bool ageConfirmed = true,
  }) async {
    final response = await _postWithRetry(
      Uri.parse('$baseUrl/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'first_name': firstName,
        'last_name': lastName,
        if (username != null && username.trim().isNotEmpty)
          'username': username.trim(),
        'password': password,
        'terms_accepted': termsAccepted,
        'age_confirmed': ageConfirmed,
        'legal_version': '2026-01',
      }),
    );

    if (response.statusCode != 201) {
      throw Exception(_errorFromResponse(response));
    }

    final auth = AuthResponse.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    await saveAuth(auth);
    return auth;
  }

  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final response = await _postWithRetry(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    final auth = AuthResponse.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    await saveAuth(auth);
    return auth;
  }

  // ── User ──

  Future<List<String>> assessmentQuestions() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/users/assessment-questions'),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => (e as Map<String, dynamic>)['text'] as String)
        .toList();
  }

  Future<MbtiResult> completeOnboarding({
    required int age,
    required String gender,
    required List<String> interests,
    required Map<String, String> responses,
  }) async {
    final headers = await _authHeaders();

    final response = await http.post(
      Uri.parse('$baseUrl/api/users/onboarding'),
      headers: headers,
      body: jsonEncode({
        'age': age,
        'gender': gender,
        'interests': interests,
        'responses': responses,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    return MbtiResult.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<UserProfile> myProfile() async {
    final headers = await _authHeaders();

    final response = await http.get(
      Uri.parse('$baseUrl/api/users/me'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    return UserProfile.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<UsernameCheckResult> checkUsername(String username) async {
    final clean = username.trim().replaceFirst(RegExp(r'^@+'), '');
    if (clean.isEmpty) {
      return const UsernameCheckResult(
        username: '',
        valid: false,
        available: false,
        reason: 'Username is required',
      );
    }
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/users/check-username/${Uri.encodeComponent(clean)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return UsernameCheckResult.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<UserProfile> updateProfile({
    String? firstName,
    String? lastName,
    String? username,
    int? age,
    String? gender,
    String? bio,
    List<String>? interests,
    String? preferredGender,
    int? minAge,
    int? maxAge,
    bool? onlyRealPhotos,
    String? moodTag,
    String? anthem,
    String? locationTag,
    double? latitude,
    double? longitude,
    int? maxDistanceKm,
    List<Map<String, String>>? prompts,
    bool? blindMode,
    bool? isPaused,
    bool? allowVoiceCalls,
    bool? allowVideoCalls,
    String? intent,
    String? work,
    String? hometown,
    int? heightCm,
    List<String>? languages,
    bool? showOnlineStatus,
    bool? sendReadReceipts,
    bool? showMbti,
    List<String>? hiddenUsernames,
    Map<String, String>? valuesLifestyle,
    Map<String, dynamic>? dealbreakers,
    Map<String, bool>? tourState,
    bool? notifMessages,
    bool? notifMatchesLikes,
    bool? notifCalls,
    bool? notifDates,
    bool? notifShowPreview,
  }) async {
    final headers = await _authHeaders();
    final body = <String, dynamic>{
      'first_name': ?firstName,
      'last_name': ?lastName,
      'username': ?username,
      'age': ?age,
      'gender': ?gender,
      'bio': ?bio,
      'interests': ?interests,
      'preferred_gender': ?preferredGender,
      'min_age': ?minAge,
      'max_age': ?maxAge,
      'only_real_photos': ?onlyRealPhotos,
      'mood_tag': ?moodTag,
      'anthem': ?anthem,
      'location_tag': ?locationTag,
      'latitude': ?latitude,
      'longitude': ?longitude,
      'max_distance_km': ?maxDistanceKm,
      'prompts': ?prompts,
      'blind_mode': ?blindMode,
      'is_paused': ?isPaused,
      'allow_voice_calls': ?allowVoiceCalls,
      'allow_video_calls': ?allowVideoCalls,
      'intent': ?intent,
      'work': ?work,
      'hometown': ?hometown,
      'height_cm': ?heightCm,
      'languages': ?languages,
      'show_online_status': ?showOnlineStatus,
      'send_read_receipts': ?sendReadReceipts,
      'show_mbti': ?showMbti,
      'hidden_usernames': ?hiddenUsernames,
      'values_lifestyle': ?valuesLifestyle,
      'dealbreakers': ?dealbreakers,
      'tour_state': ?tourState,
      'notif_messages': ?notifMessages,
      'notif_matches_likes': ?notifMatchesLikes,
      'notif_calls': ?notifCalls,
      'notif_dates': ?notifDates,
      'notif_show_preview': ?notifShowPreview,
    };

    final response = await http.patch(
      Uri.parse('$baseUrl/api/users/me'),
      headers: headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return UserProfile.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<UserProfile> verifyProfile() async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/me/verify'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return UserProfile.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<UserProfile> verifyWithSelfie(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/me/verify-selfie'),
      headers: headers,
      body: jsonEncode({
        'image_base64': base64Encode(bytes),
        'content_type': contentType,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return UserProfile.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<List<String>> reorderPhotos(List<String> photoIds) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/me/photos/reorder'),
      headers: headers,
      body: jsonEncode({'photo_ids': photoIds}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return List<String>.from((data['photos'] as List?) ?? const []);
  }

  Future<void> updatePhotoCaption(String photoId, String caption) async {
    final headers = await _authHeaders();
    final response = await http.patch(
      Uri.parse('$baseUrl/api/users/me/photo-caption'),
      headers: headers,
      body: jsonEncode({'photo_id': photoId, 'caption': caption}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<String> uploadVoiceBio(
    Uint8List bytes, {
    String contentType = 'audio/mp4',
    int durationMs = 0,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/me/voice-bio'),
      headers: headers,
      body: jsonEncode({
        'audio_base64': base64Encode(bytes),
        'content_type': contentType,
        'duration_ms': durationMs,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['voice_bio_id'] as String;
  }

  Future<void> deleteVoiceBio() async {
    final headers = await _authHeaders();
    await http.delete(
      Uri.parse('$baseUrl/api/users/me/voice-bio'),
      headers: headers,
    );
  }

  Future<String?> forgotPassword(String emailOrUsername) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/forgot-password'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'email': emailOrUsername.trim()}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['dev_code'] as String?;
  }

  Future<void> resetPassword({
    required String emailOrUsername,
    required String code,
    required String newPassword,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/reset-password'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': emailOrUsername.trim(),
        'code': code.trim(),
        'new_password': newPassword,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/change-password'),
      headers: headers,
      body: jsonEncode({
        'current_password': currentPassword,
        'new_password': newPassword,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> deleteAccount() async {
    final headers = await _authHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/api/users/me'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    await logout();
  }

  Future<String?> activateBoost() async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/me/boost'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['boosted_until'] as String?;
  }

  Future<MatchItem> getUserByUsername(String username) async {
    final clean = username.trim().replaceFirst(RegExp(r'^@+'), '');
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/users/by-username/${Uri.encodeComponent(clean)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return MatchItem.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<({String photoId, String photoVersion, List<String> photos})>
      uploadProfilePhoto(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
    bool setPrimary = false,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/me/photo'),
      headers: headers,
      body: jsonEncode({
        'image_base64': base64Encode(bytes),
        'content_type': contentType,
        'set_primary': setPrimary,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (
      photoId: (data['photo_id'] as String?) ?? (data['photo_version'] as String),
      photoVersion: data['photo_version'] as String,
      photos: List<String>.from((data['photos'] as List?) ?? const []),
    );
  }

  Future<({String photoVersion, List<String> photos})> setPrimaryPhoto(
    String photoId,
  ) async {
    final headers = await _authHeaders();
    final response = await http.patch(
      Uri.parse('$baseUrl/api/users/me/photos/primary/${Uri.encodeComponent(photoId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (
      photoVersion: data['photo_version'] as String,
      photos: List<String>.from((data['photos'] as List?) ?? const []),
    );
  }

  Future<({String? photoVersion, List<String> photos})> deletePhotoById(
    String photoId,
  ) async {
    final headers = await _authHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/api/users/me/photo/${Uri.encodeComponent(photoId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (
      photoVersion: data['photo_version'] as String?,
      photos: List<String>.from((data['photos'] as List?) ?? const []),
    );
  }

  Future<void> deleteProfilePhoto() async {
    final headers = await _authHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/api/users/me/photo'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<List<MatchItem>> searchUsers(String query, {int limit = 25}) async {
    final clean = query.trim();
    if (clean.isEmpty) return [];
    final headers = await _authHeaders();
    final uri = Uri.parse('$baseUrl/api/users/search').replace(
      queryParameters: {'q': clean, 'limit': '$limit'},
    );
    final response = await http.get(uri, headers: headers);
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => MatchItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ── Matches ──

  Future<List<MatchItem>> findMatches({
    String? interest,
    String? mbtiGroup,
    String? mood,
    String? intent,
    String? city,
    bool activeOnly = false,
    int? maxDistanceKm,
    bool nearbyOnly = false,
    bool includeSwiped = false,
  }) async {
    final headers = await _authHeaders();

    final uri = Uri.parse('$baseUrl/api/matches/find').replace(
      queryParameters: {
        'limit': '25',
        if (interest != null && interest.isNotEmpty) 'interest': interest,
        if (mbtiGroup != null && mbtiGroup.isNotEmpty) 'mbti_group': mbtiGroup,
        if (mood != null && mood.isNotEmpty) 'mood': mood,
        if (intent != null && intent.isNotEmpty) 'intent': intent,
        if (city != null && city.isNotEmpty) 'city': city,
        if (activeOnly) 'active_only': 'true',
        if (maxDistanceKm != null) 'max_distance_km': '$maxDistanceKm',
        if (nearbyOnly) 'nearby_only': 'true',
        if (includeSwiped) 'include_swiped': 'true',
      },
    );
    final response = await http.get(uri, headers: headers);

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => MatchItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MatchItem>> getMutualMatches() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/matches/mutual'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => MatchItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> unmatchUser(String otherUserId) async {
    final headers = await _authHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/api/matches/${Uri.encodeComponent(otherUserId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<MatchItem> getMatchDetail(String matchUserId) async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/matches/$matchUserId'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return MatchItem.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  // ── Chat ──

  Future<String> uploadChatImage(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/chat/upload-image'),
      headers: headers,
      body: jsonEncode({
        'image_base64': base64Encode(bytes),
        'content_type': contentType,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['image_id'] as String;
  }

  Future<String> uploadChatAudio(
    Uint8List bytes, {
    String contentType = 'audio/mp4',
    int durationMs = 0,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/chat/upload-audio'),
      headers: headers,
      body: jsonEncode({
        'audio_base64': base64Encode(bytes),
        'content_type': contentType,
        'duration_ms': durationMs,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['audio_id'] as String;
  }

  Future<ChatMessage> sendMessage({
    required String receiverId,
    String content = '',
    String? imageId,
    String? audioId,
    int? audioDurationMs,
    String? replyToId,
    bool viewOnce = false,
    Map<String, dynamic>? meta,
  }) async {
    final headers = await _authHeaders();

    final response = await http.post(
      Uri.parse('$baseUrl/api/chat/send'),
      headers: headers,
      body: jsonEncode({
        'receiver_id': receiverId,
        'content': content,
        'image_id': ?imageId,
        'audio_id': ?audioId,
        'audio_duration_ms': ?audioDurationMs,
        'reply_to_id': ?replyToId,
        if (viewOnce) 'view_once': true,
        'meta': ?meta,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    return ChatMessage.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> editMessage(String messageId, String content) async {
    final headers = await _authHeaders();
    final response = await http.patch(
      Uri.parse('$baseUrl/api/chat/message/${Uri.encodeComponent(messageId)}'),
      headers: headers,
      body: jsonEncode({'content': content}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> deleteMessage(String messageId) async {
    final headers = await _authHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/api/chat/message/${Uri.encodeComponent(messageId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<bool> togglePinMessage(String messageId) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/chat/pin/${Uri.encodeComponent(messageId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['pinned'] as bool?) ?? false;
  }

  Future<void> markViewOnceOpened(String messageId) async {
    final headers = await _authHeaders();
    await http.post(
      Uri.parse('$baseUrl/api/chat/view-once/${Uri.encodeComponent(messageId)}'),
      headers: headers,
    );
  }

  Future<Map<String, dynamic>> voteChatGame(
    String messageId,
    String choice,
  ) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/chat/game-vote/${Uri.encodeComponent(messageId)}'),
      headers: headers,
      body: jsonEncode({'choice': choice}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['meta'] as Map<String, dynamic>?) ?? {};
  }

  Future<List<Map<String, String>>> reactToMessage(
    String messageId,
    String emoji,
  ) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/chat/react/${Uri.encodeComponent(messageId)}'),
      headers: headers,
      body: jsonEncode({'emoji': emoji}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final raw = (data['reactions'] as List?) ?? const [];
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v.toString())))
        .toList();
  }

  Future<List<ChatMessage>> getConversation(String otherUserId) async {
    final headers = await _authHeaders();

    final response = await http.get(
      Uri.parse('$baseUrl/api/chat/conversation/$otherUserId'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Conversation>> getConversations() async {
    final headers = await _authHeaders();

    final response = await http.get(
      Uri.parse('$baseUrl/api/chat/conversations'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ── Icebreakers ──

  Future<List<String>> getIcebreakers(String matchUserId) async {
    final headers = await _authHeaders();

    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/icebreakers/$matchUserId'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      return [];
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return List<String>.from(data['icebreakers'] as List);
  }

  // ── Analytics ──

  Future<bool> recordSwipe({
    required String targetUserId,
    required String action,
  }) async {
    final headers = await _authHeaders();

    final response = await http.post(
      Uri.parse('$baseUrl/api/extras/swipe'),
      headers: headers,
      body: jsonEncode({
        'target_user_id': targetUserId,
        'action': action,
      }),
    );
    if (response.statusCode != 200) return false;
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['matched'] as bool?) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> undoSwipe(String targetUserId) async {
    final headers = await _authHeaders();
    await http.delete(
      Uri.parse('$baseUrl/api/extras/swipe/${Uri.encodeComponent(targetUserId)}'),
      headers: headers,
    );
  }

  Future<List<LikeReceivedItem>> getLikesReceived() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/likes-received'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => LikeReceivedItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<NotificationFeedModel> getNotificationFeed() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/notifications/feed'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return NotificationFeedModel.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> markNotificationsRead({
    List<String>? ids,
    String? type,
    String? actorId,
  }) async {
    final headers = await _authHeaders();
    await http.post(
      Uri.parse('$baseUrl/api/notifications/read'),
      headers: headers,
      body: jsonEncode({
        'ids': ?ids,
        'type': ?type,
        'actor_id': ?actorId,
      }),
    );
  }

  Future<SwipeStats> getSwipeStats() async {
    final headers = await _authHeaders();

    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/analytics'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      return SwipeStats.fromJson({});
    }

    return SwipeStats.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  // ── Report / Block ──

  Future<String> reportUser({
    required String reportedUserId,
    required String reason,
  }) async {
    final headers = await _authHeaders();

    final response = await http.post(
      Uri.parse('$baseUrl/api/extras/report'),
      headers: headers,
      body: jsonEncode({
        'reported_user_id': reportedUserId,
        'reason': reason,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['message'] as String;
  }

  Future<void> blockUser(String targetUserId) async {
    final headers = await _authHeaders();

    final response = await http.post(
      Uri.parse('$baseUrl/api/extras/block/${Uri.encodeComponent(targetUserId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> unblockUser(String targetUserId) async {
    final headers = await _authHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/api/extras/block/${Uri.encodeComponent(targetUserId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<List<MatchItem>> getBlockedUsers() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/blocked'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => MatchItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveProfile(String targetUserId) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/extras/save/${Uri.encodeComponent(targetUserId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> unsaveProfile(String targetUserId) async {
    final headers = await _authHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/api/extras/save/${Uri.encodeComponent(targetUserId)}'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<List<MatchItem>> getSavedProfiles() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/saved'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => MatchItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MatchItem>> getPassedProfiles() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/passed'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => MatchItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getIceServers() async {
    try {
      final headers = await _authHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/api/chat/ice-servers'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final raw = (data['iceServers'] as List?) ?? const [];
        return raw.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun.cloudflare.com:3478'},
    ];
  }

  Future<int> getDisappearTimer(String otherUserId) async {
    try {
      final headers = await _authHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/api/chat/disappear/${Uri.encodeComponent(otherUserId)}'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['disappear_hours'] as int?) ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  Future<void> setDisappearTimer(String otherUserId, int hours) async {
    final headers = await _authHeaders();
    final response = await http.patch(
      Uri.parse('$baseUrl/api/chat/disappear/${Uri.encodeComponent(otherUserId)}'),
      headers: headers,
      body: jsonEncode({'hours': hours}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> sendCompliment({
    required String targetUserId,
    required String targetType,
    String targetLabel = '',
    required String comment,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/extras/compliment'),
      headers: headers,
      body: jsonEncode({
        'target_user_id': targetUserId,
        'target_type': targetType,
        'target_label': targetLabel,
        'comment': comment,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> submitFeedback({
    String category = 'feedback',
    required String message,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/extras/feedback'),
      headers: headers,
      body: jsonEncode({'category': category, 'message': message}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<Map<String, dynamic>> getLegalDocuments() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/api/extras/legal'));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {
      'version': '2026-01',
      'privacy_contact': 'privacy@vynk.app',
      'safety_contact': 'safety@vynk.app',
      'documents': [
        {
          'id': 'terms',
          'title': 'Terms of Service',
          'summary': 'Eligibility (18+), community conduct, and account deletion.',
          'body':
              'You must be 18 years or older to use Vynk. Harassment, impersonation, commercial spam, scams, and minor accounts are strictly prohibited. You may permanently delete your account anytime in Profile -> Safety & Account.',
        },
        {
          'id': 'privacy',
          'title': 'Privacy Policy (GDPR / DPDP / CCPA)',
          'summary': 'Personal data processing, WebRTC ephemeral calls, and your export/erasure rights.',
          'body':
              'Vynk collects only profile, personality, match, and chat data needed to run the service. Calls use peer-to-peer WebRTC without server recording. Contact privacy@vynk.app for privacy inquiries or use Download My Data.',
        },
        {
          'id': 'safety',
          'title': 'Community & Child Safety Standards',
          'summary': 'Zero tolerance for CSAE, abuse reporting within 24h, and safe meetup standards.',
          'body':
              'Vynk is strictly for adults 18+. Suspected underage or abusive accounts can be reported or blocked in one tap, or reported to safety@vynk.app.',
        },
      ],
    };
  }

  Future<Map<String, dynamic>> exportMyData() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/users/me/export'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  // ── Compatibility Matrix ──

  Future<Map<String, dynamic>> getCompatibilityMatrix() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/compatibility-matrix'),
    );

    if (response.statusCode != 200) return {};

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getAnthemPreview(String query) async {
    try {
      final headers = await _authHeaders();
      final uri = Uri.parse('$baseUrl/api/extras/anthem-preview')
          .replace(queryParameters: {'q': query.trim()});
      final response = await http.get(uri, headers: headers);
      if (response.statusCode != 200) return {'found': false};
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return {'found': false};
    }
  }

  // ── Date Planner, Safety & Private Feedback ──

  Future<List<DatePlaceModel>> searchDatePlaces(
    String query, {
    double? lat,
    double? lon,
  }) async {
    final headers = await _authHeaders();
    final qp = <String, String>{'q': query.trim()};
    if (lat != null && lon != null) {
      qp['lat'] = lat.toString();
      qp['lon'] = lon.toString();
    }
    final uri = Uri.parse('$baseUrl/api/dates/places').replace(queryParameters: qp);
    final response = await http.get(uri, headers: headers);
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final list = (data['places'] as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => DatePlaceModel.fromJson(e.map((k, v) => MapEntry(k.toString(), v))))
        .toList();
  }

  Future<Map<String, dynamic>> createDatePlan({
    required String recipientId,
    required DatePlaceModel place,
    required DateTime scheduledAt,
    String note = '',
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/dates/plan'),
      headers: headers,
      body: jsonEncode({
        'recipient_id': recipientId,
        'place': place.toJson(),
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'note': note.trim(),
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<DatePlanModel> respondToDatePlan({
    required String dateId,
    required String action,
    DateTime? scheduledAt,
    DatePlaceModel? place,
    String? note,
  }) async {
    final headers = await _authHeaders();
    final body = <String, dynamic>{
      'action': action,
      if (scheduledAt != null) 'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      if (place != null) 'place': place.toJson(),
      if (note != null) 'note': note.trim(),
    };
    final response = await http.post(
      Uri.parse('$baseUrl/api/dates/$dateId/respond'),
      headers: headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return DatePlanModel.fromJson(
      (data['date_plan'] as Map<String, dynamic>?) ?? data,
    );
  }

  Future<List<DatePlanModel>> getDatesWith(String otherUserId) async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/dates/with/$otherUserId'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List;
    return list
        .whereType<Map>()
        .map((e) => DatePlanModel.fromJson(e.map((k, v) => MapEntry(k.toString(), v))))
        .toList();
  }

  Future<List<DatePlanModel>> getUpcomingDates() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/dates/upcoming'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    final list = jsonDecode(response.body) as List;
    return list
        .whereType<Map>()
        .map((e) => DatePlanModel.fromJson(e.map((k, v) => MapEntry(k.toString(), v))))
        .toList();
  }

  Future<void> recordDateSafetyShare({
    required String dateId,
    required int checkinAfterHours,
    String channel = 'share_sheet',
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/dates/$dateId/safety-share'),
      headers: headers,
      body: jsonEncode({
        'checkin_after_hours': checkinAfterHours,
        'channel': channel,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> recordDateSafetyCheckIn({
    required String dateId,
    required String status,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/dates/$dateId/safety-checkin'),
      headers: headers,
      body: jsonEncode({'status': status}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> submitPostDateFeedback({
    required String dateId,
    required String outcome,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/dates/$dateId/feedback'),
      headers: headers,
      body: jsonEncode({'outcome': outcome}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> trackEvent(
    String eventName, {
    Map<String, dynamic> properties = const {},
  }) async {
    try {
      final tokenValue = await token();
      if (tokenValue == null || tokenValue.isEmpty) return;
      final headers = await _authHeaders();
      await http.post(
        Uri.parse('$baseUrl/api/extras/events'),
        headers: headers,
        body: jsonEncode({
          'event_name': eventName,
          'properties': properties,
        }),
      );
    } catch (_) {}
  }

  // ── Push Tokens, Mute & Persistent Calls ──

  Future<void> registerPushDevice({
    required String deviceId,
    required String platform,
    required String fcmToken,
  }) async {
    final t = await token();
    if (t == null || t.isEmpty) return;
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/notifications/device'),
      headers: headers,
      body: jsonEncode({
        'device_id': deviceId,
        'platform': platform,
        'fcm_token': fcmToken,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
  }

  Future<void> unregisterPushDevice(String deviceId) async {
    final t = await token();
    if (t == null || t.isEmpty) return;
    final headers = await _authHeaders();
    await http.delete(
      Uri.parse('$baseUrl/api/notifications/device/$deviceId'),
      headers: headers,
    );
  }

  Future<void> setConversationMuteOnServer(
    String peerUserId,
    Duration? duration,
  ) async {
    final t = await token();
    if (t == null || t.isEmpty) return;
    final headers = await _authHeaders();
    await http.put(
      Uri.parse('$baseUrl/api/notifications/mute/$peerUserId'),
      headers: headers,
      body: jsonEncode({
        'duration_seconds': duration?.inSeconds,
      }),
    );
  }

  Future<Map<String, dynamic>> startCallSession({
    required String recipientId,
    required String callType,
    String? callId,
  }) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/calls/start'),
      headers: headers,
      body: jsonEncode({
        'recipient_id': recipientId,
        'call_type': callType,
        if (callId != null && callId.isNotEmpty) 'call_id': callId,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorFromResponse(response));
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>?> respondToCallSession({
    required String callId,
    required String action,
    String? reason,
  }) async {
    final t = await token();
    if (t == null || t.isEmpty) return null;
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/calls/$callId/respond'),
      headers: headers,
      body: jsonEncode({
        'action': action,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      }),
    );
    if (response.statusCode != 200) return null;
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>?> getCallSession(String callId) async {
    final t = await token();
    if (t == null || t.isEmpty) return null;
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/calls/$callId'),
      headers: headers,
    );
    if (response.statusCode != 200) return null;
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getActiveCalls() async {
    final t = await token();
    if (t == null || t.isEmpty) return const [];
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/calls/active'),
      headers: headers,
    );
    if (response.statusCode != 200) return const [];
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final list = (decoded['calls'] as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  String _errorFromResponse(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body.containsKey('detail')) {
        return body['detail'].toString();
      }
    } catch (_) {}

    if (response.statusCode == 401) {
      logout();
      return 'Invalid credentials or expired session';
    }
    return 'Request failed (${response.statusCode})';
  }
}
