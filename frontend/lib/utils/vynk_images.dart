import '../services/api_service.dart';

class VynkImages {
  static String heroCover() {
    return 'https://api.dicebear.com/7.x/avataaars/png?seed=vynk_hero';
  }

  static String profileThumb(String seed) {
    return 'https://api.dicebear.com/7.x/avataaars/png?seed=${Uri.encodeComponent(seed)}';
  }

  static String momentCover(dynamic seed) {
    return 'https://api.dicebear.com/7.x/avataaars/png?seed=moment_$seed';
  }

  static String profilePortrait(String seed) {
    return 'https://api.dicebear.com/7.x/avataaars/png?seed=${Uri.encodeComponent(seed)}';
  }

  static String userPhoto({
    required String userId,
    String? photoVersion,
    required String fallbackSeed,
  }) {
    if (photoVersion != null && photoVersion.isNotEmpty) {
      return '${ApiService.baseUrl}/api/users/$userId/photo?p=$photoVersion';
    }
    return profilePortrait(fallbackSeed);
  }

  static List<String> userPhotos({
    required String userId,
    List<String> photos = const [],
    String? photoVersion,
    required String fallbackSeed,
  }) {
    if (photos.isNotEmpty) {
      return photos
          .map((pid) => '${ApiService.baseUrl}/api/users/$userId/photo?p=$pid')
          .toList();
    }
    if (photoVersion != null && photoVersion.isNotEmpty) {
      return ['${ApiService.baseUrl}/api/users/$userId/photo?p=$photoVersion'];
    }
    return [profilePortrait(fallbackSeed)];
  }

  static String chatImageUrl(String imageId) {
    return '${ApiService.baseUrl}/api/chat/image/$imageId';
  }

  static String chatAudioUrl(String audioId) {
    return '${ApiService.baseUrl}/api/chat/audio/$audioId';
  }
}
