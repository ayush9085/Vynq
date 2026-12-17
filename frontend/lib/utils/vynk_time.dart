/// Shared timestamp and online presence formatting helpers.
class VynkTime {
  static String formatPresence({
    required bool isOnline,
    String? lastActiveAt,
    String fallback = 'Offline',
  }) {
    if (isOnline) return 'Active now';
    if (lastActiveAt == null || lastActiveAt.isEmpty) return fallback;
    final dt = DateTime.tryParse(lastActiveAt)?.toLocal();
    if (dt == null) return fallback;
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 2) return 'Active just now';
    if (diff.inMinutes < 60) return 'Active ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Active ${diff.inHours}h ago';
    if (diff.inDays < 7) return 'Active ${diff.inDays}d ago';
    return fallback;
  }

  static String formatShortAgo(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${dt.month}/${dt.day}';
  }
}
