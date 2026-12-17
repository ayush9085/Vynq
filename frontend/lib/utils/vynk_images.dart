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

  /// Resolves a user's uploaded profile photo URL when present, falling back
  /// to a deterministic avatar URL when no PFP has been uploaded yet.
  static String userPhoto({
    required String userId,
    String? photoVersion,
    required String fallbackSeed,
  }) {
    if (photoVersion != null && photoVersion.isNotEmpty) {
      return '${ApiService.baseUrl}/api/users/$userId/photo?v=$photoVersion';
    }
    return profilePortrait(fallbackSeed);
  }
}
