import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/api_models.dart';

class ApiService {
  static const _tokenKey = 'vynk_token';
  static const _userIdKey = 'vynk_user_id';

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

  Future<AuthResponse> register({
    required String email,
    required String firstName,
    required String lastName,
    String? username,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'first_name': firstName,
        'last_name': lastName,
        if (username != null && username.trim().isNotEmpty)
          'username': username.trim(),
        'password': password,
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
    final response = await http.post(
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
    List<Map<String, String>>? prompts,
    bool? blindMode,
    bool? isPaused,
    bool? allowVoiceCalls,
    bool? allowVideoCalls,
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
      'prompts': ?prompts,
      'blind_mode': ?blindMode,
      'is_paused': ?isPaused,
      'allow_voice_calls': ?allowVoiceCalls,
      'allow_video_calls': ?allowVideoCalls,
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
    bool activeOnly = false,
  }) async {
    final headers = await _authHeaders();

    final uri = Uri.parse('$baseUrl/api/matches/find').replace(
      queryParameters: {
        'limit': '25',
        if (interest != null && interest.isNotEmpty) 'interest': interest,
        if (mbtiGroup != null && mbtiGroup.isNotEmpty) 'mbti_group': mbtiGroup,
        if (mood != null && mood.isNotEmpty) 'mood': mood,
        if (activeOnly) 'active_only': 'true',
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

    await http.post(
      Uri.parse('$baseUrl/api/extras/block/$targetUserId'),
      headers: headers,
    );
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

  // ── Compatibility Matrix ──

  Future<Map<String, dynamic>> getCompatibilityMatrix() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/extras/compatibility-matrix'),
    );

    if (response.statusCode != 200) return {};

    return jsonDecode(response.body) as Map<String, dynamic>;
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
