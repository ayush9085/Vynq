import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../motion.dart';
import '../../theme.dart';
import '../../widgets/vynk_components.dart';

class AnalyticsDashboardScreen extends StatelessWidget {
  const AnalyticsDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final reduce = VynkMotion.reduceMotion(context);

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: VynkBackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: Text(
          'Analytics & Insights',
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Personality Profile Summary Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: VynkColors.heroGradient,
                borderRadius: BorderRadius.circular(24),
                boxShadow: VynkColors.primaryGlow(opacity: 0.28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.psychology_rounded,
                          color: Colors.white, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Personality Profile Summary',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your cognitive dimensions reflect strong Intuitive (N) & Feeling (F) tendencies. Matches with INFJ & INTJ have an estimated 95%+ compatibility rating.',
                    style: GoogleFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            Text(
              'MBTI Spectrum Breakdown',
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Dynamic cognitive distribution across the four primary dimensions',
              style: GoogleFonts.outfit(
                color: VynkColors.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),

            _buildSpectrumBar(
                context, 'Extraversion (E)', 'Introversion (I)', 0.65, VynkColors.primary, reduce),
            const SizedBox(height: 12),
            _buildSpectrumBar(
                context, 'Intuition (N)', 'Sensing (S)', 0.82, VynkColors.accentLight, reduce),
            const SizedBox(height: 12),
            _buildSpectrumBar(
                context, 'Feeling (F)', 'Thinking (T)', 0.74, VynkColors.superLike, reduce),
            const SizedBox(height: 12),
            _buildSpectrumBar(
                context, 'Perceiving (P)', 'Judging (J)', 0.58, VynkColors.gold, reduce),
            const SizedBox(height: 24),

            // Deep Dive Glass Card
            VynkGlassCard(
              padding: const EdgeInsets.all(20),
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_graph_rounded,
                          color: VynkColors.primary, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Synthesis Methodology',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Vynk uses a structured questionnaire to calculate your primary cognitive preferences. As you engage with conversations and prompts, dimensional confidence calibrates in real-time.',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSpectrumBar(
    BuildContext context,
    String left,
    String right,
    double val,
    Color accentColor,
    bool reduce,
  ) {
    final pct = (val * 100).toInt();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VynkColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: VynkColors.borderSubtle,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  left,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$pct%',
                  style: GoogleFonts.outfit(
                    color: accentColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: reduce ? val : 0.0, end: val),
              duration: VynkMotion.resolve(
                context,
                const Duration(milliseconds: 650),
              ),
              curve: VynkMotion.easeOut,
              builder: (context, animVal, _) {
                return LinearProgressIndicator(
                  value: animVal,
                  minHeight: 8,
                  backgroundColor: VynkColors.surfaceLight,
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
