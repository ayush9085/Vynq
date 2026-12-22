class AuthResponse {
  final String accessToken;
  final String userId;

  AuthResponse({required this.accessToken, required this.userId});

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      accessToken: json['access_token'] as String,
      userId: json['user_id'] as String,
    );
  }
}

class MbtiResult {
  final String mbti;
  final double confidence;
  final String message;
  final Map<String, dynamic> axisScores;
  final String typeDescription;
  final int totalKeywords;
  final int tokensAnalyzed;

  MbtiResult({
    required this.mbti,
    required this.confidence,
    required this.message,
    this.axisScores = const {},
    this.typeDescription = '',
    this.totalKeywords = 0,
    this.tokensAnalyzed = 0,
  });

  factory MbtiResult.fromJson(Map<String, dynamic> json) {
    return MbtiResult(
      mbti: json['mbti'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      message: json['message'] as String,
      axisScores: (json['axis_scores'] as Map<String, dynamic>?) ?? {},
      typeDescription: (json['type_description'] as String?) ?? '',
      totalKeywords: (json['total_keywords_detected'] as int?) ?? 0,
      tokensAnalyzed: (json['tokens_analyzed'] as int?) ?? 0,
    );
  }
}

class MatchItem {
  final String matchUserId;
  final String name;
  final String? username;
  final int? age;
  final String mbti;
  final double compatibilityScore;
  final List<String> sharedInterests;
  final String explanation;
  final List<String> reasons;
  final String? bio;
  final String? photoVersion;
  final List<String> photos;
  final String? moodTag;
  final String? anthem;
  final String? locationTag;
  final double? distanceKm;
  final List<Map<String, String>> prompts;
  final bool blindMode;
  final int messageCount;
  final bool isOnline;
  final String? lastActiveAt;
  final bool isSaved;
  final bool isVerified;
  final bool allowVoiceCalls;
  final bool allowVideoCalls;
  final String? intent;
  final String? work;
  final String? hometown;
  final int? heightCm;
  final List<String> languages;
  final String? voiceBioId;
  final Map<String, String> photoCaptions;
  final List<String> connectionInsights;
  final Map<String, String> valuesLifestyle;

  MatchItem({
    required this.matchUserId,
    required this.name,
    this.username,
    this.age,
    required this.mbti,
    required this.compatibilityScore,
    required this.sharedInterests,
    required this.explanation,
    required this.reasons,
    this.connectionInsights = const [],
    this.bio,
    this.photoVersion,
    this.photos = const [],
    this.moodTag,
    this.anthem,
    this.locationTag,
    this.distanceKm,
    this.prompts = const [],
    this.blindMode = false,
    this.messageCount = 0,
    this.isOnline = false,
    this.lastActiveAt,
    this.isSaved = false,
    this.isVerified = false,
    this.allowVoiceCalls = true,
    this.allowVideoCalls = true,
    this.intent,
    this.work,
    this.hometown,
    this.heightCm,
    this.languages = const [],
    this.voiceBioId,
    this.photoCaptions = const {},
    this.valuesLifestyle = const {},
  });

  bool get shouldBlurPhoto => blindMode && messageCount < 3;

  factory MatchItem.fromJson(Map<String, dynamic> json) {
    final pv = json['photo_version'] as String?;
    final rawPhotos = List<String>.from((json['photos'] as List?) ?? const []);
    final rawPrompts = (json['prompts'] as List?) ?? const [];
    final reasonsList = List<String>.from((json['reasons'] as List?) ?? const []);
    final insightsList = List<String>.from(
      (json['connection_insights'] as List?) ?? reasonsList,
    );
    return MatchItem(
      matchUserId: json['match_user_id'] as String,
      name: json['name'] as String,
      username: json['username'] as String?,
      age: json['age'] as int?,
      mbti: (json['mbti'] as String?) ?? '',
      compatibilityScore: ((json['compatibility_score'] as num?) ?? 0).toDouble(),
      sharedInterests: List<String>.from((json['shared_interests'] as List?) ?? const []),
      explanation: (json['explanation'] as String?) ?? '',
      reasons: reasonsList,
      connectionInsights: insightsList,
      bio: json['bio'] as String?,
      photoVersion: pv,
      photos: rawPhotos.isNotEmpty ? rawPhotos : (pv != null ? [pv] : const []),
      moodTag: json['mood_tag'] as String?,
      anthem: json['anthem'] as String?,
      locationTag: json['location_tag'] as String?,
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      prompts: rawPrompts
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v.toString())))
          .toList(),
      blindMode: (json['blind_mode'] as bool?) ?? false,
      messageCount: (json['message_count'] as int?) ?? 0,
      isOnline: (json['is_online'] as bool?) ?? false,
      lastActiveAt: json['last_active_at'] as String?,
      isSaved: (json['is_saved'] as bool?) ?? false,
      isVerified: (json['is_verified'] as bool?) ?? false,
      allowVoiceCalls: (json['allow_voice_calls'] as bool?) ?? true,
      allowVideoCalls: (json['allow_video_calls'] as bool?) ?? true,
      intent: json['intent'] as String?,
      work: json['work'] as String?,
      hometown: json['hometown'] as String?,
      heightCm: json['height_cm'] as int?,
      languages: List<String>.from((json['languages'] as List?) ?? const []),
      voiceBioId: json['voice_bio_id'] as String?,
      photoCaptions: ((json['photo_captions'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
      valuesLifestyle: ((json['values_lifestyle'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
    );
  }
}

class ProfileCompletionSuggestion {
  final String id;
  final String label;
  final String action;

  const ProfileCompletionSuggestion({
    required this.id,
    required this.label,
    required this.action,
  });

  factory ProfileCompletionSuggestion.fromJson(Map<String, dynamic> json) {
    return ProfileCompletionSuggestion(
      id: (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      action: (json['action'] as String?) ?? 'edit_profile',
    );
  }
}

class ProfileCompletionModel {
  final int percent;
  final List<ProfileCompletionSuggestion> suggestions;

  const ProfileCompletionModel({
    required this.percent,
    this.suggestions = const [],
  });

  bool get isComplete => percent >= 90 || suggestions.isEmpty;

  factory ProfileCompletionModel.fromJson(Map<String, dynamic> json) {
    final rawSuggestions = (json['suggestions'] as List?) ?? const [];
    return ProfileCompletionModel(
      percent: (json['percent'] as int?) ?? 0,
      suggestions: rawSuggestions
          .whereType<Map>()
          .map(
            (e) => ProfileCompletionSuggestion.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList(),
    );
  }
}

class UserProfile {
  final String id;
  final String firstName;
  final String lastName;
  final String? username;
  final int? age;
  final String? gender;
  final String? bio;
  final List<String> interests;
  final String? mbti;
  final double? confidence;
  final String? photoVersion;
  final List<String> photos;
  final String? preferredGender;
  final int minAge;
  final int maxAge;
  final bool onlyRealPhotos;
  final String? moodTag;
  final String? anthem;
  final String? locationTag;
  final double? latitude;
  final double? longitude;
  final int maxDistanceKm;
  final List<Map<String, String>> prompts;
  final bool blindMode;
  final bool isPaused;
  final bool isVerified;
  final String? lastActiveAt;
  final bool allowVoiceCalls;
  final bool allowVideoCalls;
  final String? intent;
  final String? work;
  final String? hometown;
  final int? heightCm;
  final List<String> languages;
  final String? voiceBioId;
  final Map<String, String> photoCaptions;
  final bool showOnlineStatus;
  final bool sendReadReceipts;
  final bool showMbti;
  final List<String> hiddenUsernames;
  final Map<String, String> valuesLifestyle;
  final Map<String, dynamic> dealbreakers;
  final Map<String, bool> tourState;
  final ProfileCompletionModel? profileCompletion;
  final bool notifMessages;
  final bool notifMatchesLikes;
  final bool notifCalls;
  final bool notifDates;
  final bool notifShowPreview;

  UserProfile({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.username,
    this.age,
    this.gender,
    this.bio,
    required this.interests,
    this.mbti,
    this.confidence,
    this.photoVersion,
    this.photos = const [],
    this.preferredGender,
    this.minAge = 18,
    this.maxAge = 99,
    this.onlyRealPhotos = false,
    this.moodTag,
    this.anthem,
    this.locationTag,
    this.latitude,
    this.longitude,
    this.maxDistanceKm = 100,
    this.prompts = const [],
    this.blindMode = false,
    this.isPaused = false,
    this.isVerified = false,
    this.lastActiveAt,
    this.allowVoiceCalls = true,
    this.allowVideoCalls = true,
    this.intent,
    this.work,
    this.hometown,
    this.heightCm,
    this.languages = const [],
    this.voiceBioId,
    this.photoCaptions = const {},
    this.showOnlineStatus = true,
    this.sendReadReceipts = true,
    this.showMbti = true,
    this.hiddenUsernames = const [],
    this.valuesLifestyle = const {},
    this.dealbreakers = const {},
    this.tourState = const {},
    this.profileCompletion,
    this.notifMessages = true,
    this.notifMatchesLikes = true,
    this.notifCalls = true,
    this.notifDates = true,
    this.notifShowPreview = true,
  });

  /// Builds the exact public representation of this profile as seen by others.
  MatchItem toPreviewMatchItem() {
    final cleanName = '$firstName $lastName'.trim();
    return MatchItem(
      matchUserId: id,
      name: cleanName.isNotEmpty ? cleanName : 'You',
      username: username,
      age: age,
      mbti: (showMbti && mbti != null && mbti!.isNotEmpty) ? mbti! : 'Vynk',
      compatibilityScore: 0,
      sharedInterests: interests,
      explanation: '',
      reasons: const [],
      connectionInsights: const [],
      bio: bio,
      photoVersion: photoVersion,
      photos: photos,
      moodTag: moodTag,
      anthem: null,
      locationTag: locationTag,
      distanceKm: null,
      prompts: prompts
          .where((p) => (p['answer'] ?? '').trim().isNotEmpty)
          .toList(),
      blindMode: blindMode,
      messageCount: 99,
      isOnline: showOnlineStatus,
      lastActiveAt: showOnlineStatus ? lastActiveAt : null,
      isSaved: false,
      isVerified: isVerified,
      allowVoiceCalls: allowVoiceCalls,
      allowVideoCalls: allowVideoCalls,
      intent: intent,
      work: work,
      hometown: hometown,
      heightCm: heightCm,
      languages: languages,
      voiceBioId: voiceBioId,
      photoCaptions: photoCaptions,
      valuesLifestyle: valuesLifestyle,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final pv = json['photo_version'] as String?;
    final rawPhotos = List<String>.from((json['photos'] as List?) ?? const []);
    final rawPrompts = (json['prompts'] as List?) ?? const [];
    return UserProfile(
      id: json['id'] as String,
      firstName: json['first_name'] as String,
      lastName: json['last_name'] as String,
      username: json['username'] as String?,
      age: json['age'] as int?,
      gender: json['gender'] as String?,
      bio: json['bio'] as String?,
      interests: List<String>.from(json['interests'] as List? ?? []),
      mbti: json['mbti'] as String?,
      confidence: (json['mbti_confidence'] as num?)?.toDouble(),
      photoVersion: pv,
      photos: rawPhotos.isNotEmpty ? rawPhotos : (pv != null ? [pv] : const []),
      preferredGender: json['preferred_gender'] as String?,
      minAge: (json['min_age'] as int?) ?? 18,
      maxAge: (json['max_age'] as int?) ?? 99,
      onlyRealPhotos: (json['only_real_photos'] as bool?) ?? false,
      moodTag: json['mood_tag'] as String?,
      anthem: json['anthem'] as String?,
      locationTag: json['location_tag'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      maxDistanceKm: (json['max_distance_km'] as int?) ?? 100,
      prompts: rawPrompts
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v.toString())))
          .toList(),
      blindMode: (json['blind_mode'] as bool?) ?? false,
      isPaused: (json['is_paused'] as bool?) ?? false,
      isVerified: (json['is_verified'] as bool?) ?? false,
      lastActiveAt: json['last_active_at'] as String?,
      allowVoiceCalls: (json['allow_voice_calls'] as bool?) ?? true,
      allowVideoCalls: (json['allow_video_calls'] as bool?) ?? true,
      intent: json['intent'] as String?,
      work: json['work'] as String?,
      hometown: json['hometown'] as String?,
      heightCm: json['height_cm'] as int?,
      languages: List<String>.from((json['languages'] as List?) ?? const []),
      voiceBioId: json['voice_bio_id'] as String?,
      photoCaptions: ((json['photo_captions'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
      showOnlineStatus: (json['show_online_status'] as bool?) ?? true,
      sendReadReceipts: (json['send_read_receipts'] as bool?) ?? true,
      showMbti: (json['show_mbti'] as bool?) ?? true,
      hiddenUsernames:
          List<String>.from((json['hidden_usernames'] as List?) ?? const []),
      valuesLifestyle: ((json['values_lifestyle'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
      dealbreakers: ((json['dealbreakers'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v)),
      tourState: ((json['tour_state'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v == true)),
      profileCompletion: json['profile_completion'] is Map
          ? ProfileCompletionModel.fromJson(
              (json['profile_completion'] as Map)
                  .map((k, v) => MapEntry(k.toString(), v)),
            )
          : null,
      notifMessages: (json['notif_messages'] as bool?) ?? true,
      notifMatchesLikes: (json['notif_matches_likes'] as bool?) ?? true,
      notifCalls: (json['notif_calls'] as bool?) ?? true,
      notifDates: (json['notif_dates'] as bool?) ?? true,
      notifShowPreview: (json['notif_show_preview'] as bool?) ?? true,
    );
  }
}

// ── Chat ──

class ChatMessage {
  final String id;
  final String senderId;
  final String receiverId;
  final String content;
  final String timestamp;
  final String senderName;
  final bool read;
  final String? imageId;
  final String? audioId;
  final int? audioDurationMs;
  final Map<String, dynamic>? replyTo;
  final List<Map<String, String>> reactions;
  final bool edited;
  final bool pinned;
  final bool viewOnce;
  final bool viewedOnce;
  final Map<String, dynamic>? meta;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.timestamp,
    this.senderName = '',
    this.read = false,
    this.imageId,
    this.audioId,
    this.audioDurationMs,
    this.replyTo,
    this.reactions = const [],
    this.edited = false,
    this.pinned = false,
    this.viewOnce = false,
    this.viewedOnce = false,
    this.meta,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawReactions = (json['reactions'] as List?) ?? const [];
    return ChatMessage(
      id: json['id'] as String,
      senderId: json['sender_id'] as String,
      receiverId: json['receiver_id'] as String,
      content: (json['content'] as String?) ?? '',
      timestamp: json['timestamp'] as String,
      senderName: (json['sender_name'] as String?) ?? '',
      read: (json['read'] as bool?) ?? false,
      imageId: json['image_id'] as String?,
      audioId: json['audio_id'] as String?,
      audioDurationMs: json['audio_duration_ms'] as int?,
      replyTo: json['reply_to'] as Map<String, dynamic>?,
      reactions: rawReactions
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v.toString())))
          .toList(),
      edited: (json['edited'] as bool?) ?? false,
      pinned: (json['pinned'] as bool?) ?? false,
      viewOnce: (json['view_once'] as bool?) ?? false,
      viewedOnce: (json['viewed_once'] as bool?) ?? false,
      meta: json['meta'] as Map<String, dynamic>?,
    );
  }
}

class Conversation {
  final String userId;
  final String name;
  final String? username;
  final String mbti;
  final String? photoVersion;
  final String lastMessage;
  final String timestamp;
  final bool isSender;
  final bool yourTurn;
  final int unreadCount;
  final bool isOnline;
  final String? lastActiveAt;

  Conversation({
    required this.userId,
    required this.name,
    this.username,
    required this.mbti,
    this.photoVersion,
    required this.lastMessage,
    required this.timestamp,
    required this.isSender,
    this.yourTurn = false,
    this.unreadCount = 0,
    this.isOnline = false,
    this.lastActiveAt,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final sender = (json['is_sender'] as bool?) ?? false;
    return Conversation(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      username: json['username'] as String?,
      mbti: (json['mbti'] as String?) ?? '',
      photoVersion: json['photo_version'] as String?,
      lastMessage: json['last_message'] as String,
      timestamp: json['timestamp'] as String,
      isSender: sender,
      yourTurn: (json['your_turn'] as bool?) ?? !sender,
      unreadCount: (json['unread_count'] as int?) ?? 0,
      isOnline: (json['is_online'] as bool?) ?? false,
      lastActiveAt: json['last_active_at'] as String?,
    );
  }
}

class UsernameCheckResult {
  final String username;
  final bool valid;
  final bool available;
  final String? reason;

  const UsernameCheckResult({
    required this.username,
    required this.valid,
    required this.available,
    this.reason,
  });

  factory UsernameCheckResult.fromJson(Map<String, dynamic> json) {
    return UsernameCheckResult(
      username: (json['username'] as String?) ?? '',
      valid: (json['valid'] as bool?) ?? false,
      available: (json['available'] as bool?) ?? false,
      reason: json['reason'] as String?,
    );
  }
}

class LikeReceivedItem {
  final MatchItem match;
  final int? age;
  final String action;
  final String timestamp;
  final bool isMatch;

  LikeReceivedItem({
    required this.match,
    this.age,
    required this.action,
    required this.timestamp,
    this.isMatch = false,
  });

  factory LikeReceivedItem.fromJson(Map<String, dynamic> json) {
    return LikeReceivedItem(
      match: MatchItem.fromJson(json),
      age: json['age'] as int?,
      action: (json['action'] as String?) ?? 'like',
      timestamp: (json['timestamp'] as String?) ?? '',
      isMatch: (json['is_match'] as bool?) ?? false,
    );
  }
}

class NotificationEventModel {
  final String id;
  final String type;
  final String title;
  final String body;
  final String actorId;
  final String actorName;
  final String? actorUsername;
  final String actorMbti;
  final String? actorPhotoVersion;
  final String? refId;
  final String createdAt;
  final bool read;

  NotificationEventModel({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.actorId,
    required this.actorName,
    this.actorUsername,
    this.actorMbti = '',
    this.actorPhotoVersion,
    this.refId,
    required this.createdAt,
    this.read = false,
  });

  factory NotificationEventModel.fromJson(Map<String, dynamic> json) {
    return NotificationEventModel(
      id: json['id'] as String,
      type: (json['type'] as String?) ?? 'info',
      title: (json['title'] as String?) ?? 'Vynk',
      body: (json['body'] as String?) ?? '',
      actorId: (json['actor_id'] as String?) ?? '',
      actorName: (json['actor_name'] as String?) ?? 'Someone',
      actorUsername: json['actor_username'] as String?,
      actorMbti: (json['actor_mbti'] as String?) ?? '',
      actorPhotoVersion: json['actor_photo_version'] as String?,
      refId: json['ref_id'] as String?,
      createdAt: (json['created_at'] as String?) ?? '',
      read: (json['read'] as bool?) ?? false,
    );
  }
}

class NotificationFeedModel {
  final int unreadCount;
  final int unreadMessagesCount;
  final int unreadLikesCount;
  final List<NotificationEventModel> events;

  const NotificationFeedModel({
    this.unreadCount = 0,
    this.unreadMessagesCount = 0,
    this.unreadLikesCount = 0,
    this.events = const [],
  });

  factory NotificationFeedModel.fromJson(Map<String, dynamic> json) {
    return NotificationFeedModel(
      unreadCount: (json['unread_count'] as int?) ?? 0,
      unreadMessagesCount: (json['unread_messages_count'] as int?) ?? 0,
      unreadLikesCount: (json['unread_likes_count'] as int?) ?? 0,
      events: ((json['events'] as List?) ?? [])
          .map((e) => NotificationEventModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

// ── Analytics ──

class SwipeStats {
  final int totalSwipes;
  final int likes;
  final int passes;
  final int superLikes;
  final double likeRate;
  final double avgCompatibility;
  final String topMatchType;
  final List<Map<String, dynamic>> swipeHistory;

  SwipeStats({
    required this.totalSwipes,
    required this.likes,
    required this.passes,
    required this.superLikes,
    required this.likeRate,
    this.avgCompatibility = 0.0,
    required this.topMatchType,
    required this.swipeHistory,
  });

  factory SwipeStats.fromJson(Map<String, dynamic> json) {
    return SwipeStats(
      totalSwipes: (json['total_swipes'] as int?) ?? 0,
      likes: (json['likes'] as int?) ?? 0,
      passes: (json['passes'] as int?) ?? 0,
      superLikes: (json['super_likes'] as int?) ?? 0,
      likeRate: (json['like_rate'] as num?)?.toDouble() ?? 0,
      avgCompatibility: (json['avg_compatibility'] as num?)?.toDouble() ?? 0,
      topMatchType: (json['top_match_type'] as String?) ?? '',
      swipeHistory: List<Map<String, dynamic>>.from(
        (json['swipe_history'] as List?) ?? [],
      ),
    );
  }
}

// ── Date Planner & Safety ──

class DatePlaceModel {
  final String providerPlaceId;
  final String placeName;
  final String formattedAddress;
  final double? latitude;
  final double? longitude;
  final String? mapsUrl;
  final String provider;

  const DatePlaceModel({
    required this.providerPlaceId,
    required this.placeName,
    this.formattedAddress = '',
    this.latitude,
    this.longitude,
    this.mapsUrl,
    this.provider = 'manual',
  });

  factory DatePlaceModel.fromJson(Map<String, dynamic> json) {
    return DatePlaceModel(
      providerPlaceId: (json['provider_place_id'] as String?) ?? '',
      placeName: (json['place_name'] as String?) ?? '',
      formattedAddress: (json['formatted_address'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      mapsUrl: json['maps_url'] as String?,
      provider: (json['provider'] as String?) ?? 'manual',
    );
  }

  Map<String, dynamic> toJson() => {
        'provider_place_id': providerPlaceId,
        'place_name': placeName,
        'formatted_address': formattedAddress,
        'latitude': latitude,
        'longitude': longitude,
        'maps_url': mapsUrl,
        'provider': provider,
      };
}

class DatePlanModel {
  final String id;
  final String senderId;
  final String recipientId;
  final String status;
  final DatePlaceModel place;
  final String scheduledAt;
  final String note;
  final Map<String, dynamic>? rescheduleProposal;
  final String? messageId;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> mySafety;
  final bool myFeedbackSubmitted;
  final String? otherUserId;
  final String? otherUserName;

  const DatePlanModel({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.status,
    required this.place,
    required this.scheduledAt,
    this.note = '',
    this.rescheduleProposal,
    this.messageId,
    this.createdAt = '',
    this.updatedAt = '',
    this.mySafety = const {},
    this.myFeedbackSubmitted = false,
    this.otherUserId,
    this.otherUserName,
  });

  DateTime? get scheduledDateTime => DateTime.tryParse(scheduledAt)?.toLocal();

  String? get safetyCheckinStatus => mySafety['checkin_status'] as String?;

  int get checkinAfterHours => (mySafety['checkin_after_hours'] as int?) ?? 3;

  String? get safetySharedAt => mySafety['shared_at'] as String?;

  factory DatePlanModel.fromJson(Map<String, dynamic> json) {
    final placeMap = (json['place'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v),
        ) ??
        const <String, dynamic>{};
    final safetyMap = (json['my_safety'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v),
        ) ??
        const <String, dynamic>{};
    final resched = json['reschedule_proposal'] is Map
        ? (json['reschedule_proposal'] as Map)
            .map((k, v) => MapEntry(k.toString(), v))
        : null;
    return DatePlanModel(
      id: (json['id'] as String?) ?? '',
      senderId: (json['sender_id'] as String?) ?? '',
      recipientId: (json['recipient_id'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'proposed',
      place: DatePlaceModel.fromJson(placeMap),
      scheduledAt: (json['scheduled_at'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      rescheduleProposal: resched,
      messageId: json['message_id'] as String?,
      createdAt: (json['created_at'] as String?) ?? '',
      updatedAt: (json['updated_at'] as String?) ?? '',
      mySafety: safetyMap,
      myFeedbackSubmitted: (json['my_feedback_submitted'] as bool?) ?? false,
      otherUserId: json['other_user_id'] as String?,
      otherUserName: json['other_user_name'] as String?,
    );
  }
}
