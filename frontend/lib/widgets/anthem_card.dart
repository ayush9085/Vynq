import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme.dart';

/// Restrained Favorite Anthem placeholder shown only in the owner's
/// Profile & Edit Profile views until licensed audio integrations launch.
class AnthemPremiumCard extends StatelessWidget {
  final String? savedAnthem;
  final bool compact;

  const AnthemPremiumCard({
    super.key,
    this.savedAnthem,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = (savedAnthem ?? '').trim().isNotEmpty;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: compact ? 11 : 13,
      ),
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.circular(VynkRadii.md),
        border: Border.all(color: VynkColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: VynkColors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.music_note_rounded,
              color: VynkColors.accentLight,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Favorite Anthem',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  hasText
                      ? savedAnthem!.trim()
                      : 'Share your signature song · Vynk Premium',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VynkText.metadata(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: VynkColors.surfaceLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: VynkColors.borderSubtle),
            ),
            child: Text(
              'Coming soon',
              style: GoogleFonts.outfit(
                color: VynkColors.accentLight,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
