import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme.dart';
import 'vynk_components.dart';

/// Displays a 4-axis MBTI comparison ("Where You Click & Watch Out For").
class MbtiSpectrumComparisonCard extends StatelessWidget {
  final String myMbti;
  final String theirMbti;
  final String theirName;

  const MbtiSpectrumComparisonCard({
    super.key,
    required this.myMbti,
    required this.theirMbti,
    required this.theirName,
  });

  static const _axes = [
    ('E', 'I', 'Energy', 'Social spark vs quiet recharge'),
    ('N', 'S', 'Worldview', 'Big-picture ideas vs grounded details'),
    ('F', 'T', 'Decisions', 'Empathy & values vs logic & clarity'),
    ('P', 'J', 'Rhythm', 'Spontaneous flow vs structured plans'),
  ];

  @override
  Widget build(BuildContext context) {
    final mine = myMbti.toUpperCase().padRight(4, 'X');
    final theirs = theirMbti.toUpperCase().padRight(4, 'X');
    final clicks = <String>[];
    final watchOuts = <String>[];

    if (mine.length >= 4 && theirs.length >= 4 && theirs != '----') {
      if (mine[1] == theirs[1]) {
        clicks.add(
          mine[1] == 'N'
              ? 'You both naturally vibe over deep ideas and future plans.'
              : 'You both appreciate practical, present-moment experiences.',
        );
      } else {
        watchOuts.add(
          'One speaks in big-picture possibilities while the other prefers concrete details.',
        );
      }

      if (mine[2] != theirs[2]) {
        clicks.add(
          'Your Thinking/Feeling contrast creates healthy balance under stress.',
        );
      } else {
        clicks.add('You share a very similar emotional decision style.');
      }

      if (mine[3] != theirs[3]) {
        watchOuts.add(
          'P vs J pacing: agree early on spontaneous vs planned dates.',
        );
      } else {
        clicks.add(
          mine[3] == 'J'
              ? 'Plans actually get locked in instead of staying "maybe soon".'
              : 'Easygoing plans with zero rigid pressure.',
        );
      }
    }

    return VynkGlassCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.compare_arrows_rounded,
                color: VynkColors.accentLight,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '4-Axis MBTI Chemistry ($mine × $theirs)',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < 4; i++) ...[
            _axisRow(
              label: _axes[i].$3,
              hint: _axes[i].$4,
              myLetter: mine[i],
              theirLetter: theirs[i],
            ),
            if (i < 3) const SizedBox(height: 10),
          ],
          if (clicks.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'WHERE YOU CLICK',
              style: GoogleFonts.outfit(
                color: VynkColors.success,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            for (final c in clicks)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $c',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ),
          ],
          if (watchOuts.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'WATCH OUT FOR',
              style: GoogleFonts.outfit(
                color: const Color(0xFFF59E0B),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            for (final w in watchOuts)
              Text(
                '• $w',
                style: GoogleFonts.outfit(
                  color: VynkColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _axisRow({
    required String label,
    required String hint,
    required String myLetter,
    required String theirLetter,
  }) {
    final same = myLetter == theirLetter;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  color: VynkColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _letterPill(myLetter, VynkColors.primary),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Icon(
            same ? Icons.link_rounded : Icons.sync_alt_rounded,
            size: 14,
            color: same ? VynkColors.success : VynkColors.accentLight,
          ),
        ),
        _letterPill(theirLetter, VynkColors.accent),
      ],
    );
  }

  Widget _letterPill(String letter, Color color) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        letter,
        style: GoogleFonts.outfit(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}
