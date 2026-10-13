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
}
