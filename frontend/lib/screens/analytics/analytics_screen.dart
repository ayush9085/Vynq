import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../theme.dart';
import '../../widgets/vynk_components.dart';

class AnalyticsDashboardScreen extends StatefulWidget {
  const AnalyticsDashboardScreen({super.key});

  @override
  State<AnalyticsDashboardScreen> createState() =>
      _AnalyticsDashboardScreenState();
}

class _AnalyticsDashboardScreenState extends State<AnalyticsDashboardScreen> {
  final _api = ApiService();
  bool _loading = true;
  UserProfile? _me;
  SwipeStats _stats = SwipeStats(
    totalSwipes: 0,
    likes: 0,
    passes: 0,
    superLikes: 0,
    likeRate: 0,
    topMatchType: '',
    avgCompatibility: 0,
    swipeHistory: const [],
  );

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final token = await _api.token();
      if (token == null || token.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      UserProfile? me;
      try {
        me = await _api.myProfile();
      } catch (_) {}
      final stats = await _api.getSwipeStats();
      if (!mounted) return;
      setState(() {
        _me = me;
        _stats = stats;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  (double ei, double ns, double ft, double pj) _spectrumForMbti(
    String mbti,
    double confidence,
  ) {
    final strength = (0.58 + (confidence.clamp(0.4, 1.0) - 0.4) * 0.45)
        .clamp(0.55, 0.88);
    if (mbti.length < 4) return (0.5, 0.5, 0.5, 0.5);
    return (
      mbti[0] == 'E' ? strength : 1.0 - strength,
      mbti[1] == 'N' ? strength : 1.0 - strength,
      mbti[2] == 'F' ? strength : 1.0 - strength,
      mbti[3] == 'P' ? strength : 1.0 - strength,
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final reduce = VynkMotion.reduceMotion(context);
    final mbti = (_me?.mbti ?? '').toUpperCase();
    final conf = _me?.confidence ?? 0.78;
    final (ei, ns, ft, pj) = _spectrumForMbti(mbti, conf);

    final summaryText = mbti.length == 4
        ? 'Your profile reads $mbti (${(conf * 100).round()}% confidence). '
            '${_stats.topMatchType.isNotEmpty ? "Most of your likes lean toward ${_stats.topMatchType} with ${_stats.avgCompatibility.toStringAsFixed(0)}% average chemistry." : "Start swiping in Discover to build live match insights."}'
        : 'Complete your personality assessment or swipe in Discover to unlock live compatibility analytics.';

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
      body: RefreshIndicator(
        color: VynkColors.primary,
        backgroundColor: VynkColors.surface,
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                            mbti.length == 4
                                ? 'Personality Summary · $mbti'
                                : 'Personality Profile Summary',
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
                      summaryText,
                      style: GoogleFonts.outfit(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => context.push('/onboarding'),
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.16),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Retake Quiz'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              Text(
                'Swipe & Match Activity',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                Row(
                  children: [
                    _metricTile('Swipes', '${_stats.totalSwipes}'),
                    const SizedBox(width: 10),
                    _metricTile('Likes', '${_stats.likes + _stats.superLikes}'),
                    const SizedBox(width: 10),
                    _metricTile(
                      'Avg Match',
                      _stats.avgCompatibility > 0
                          ? '${_stats.avgCompatibility.toStringAsFixed(0)}%'
                          : '—',
                    ),
                  ],
                ),
              const SizedBox(height: 26),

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
                mbti.length == 4
                    ? 'Derived from your $mbti assessment profile'
                    : 'Estimated cognitive distribution across the four dimensions',
                style: GoogleFonts.outfit(
                  color: VynkColors.textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),

              _buildSpectrumBar(
                context,
                'Extraversion (E)',
                'Introversion (I)',
                ei,
                VynkColors.primary,
                reduce,
              ),
              const SizedBox(height: 12),
              _buildSpectrumBar(
                context,
                'Intuition (N)',
                'Sensing (S)',
                ns,
                VynkColors.accentLight,
                reduce,
              ),
              const SizedBox(height: 12),
              _buildSpectrumBar(
                context,
                'Feeling (F)',
                'Thinking (T)',
                ft,
                VynkColors.superLike,
                reduce,
              ),
              const SizedBox(height: 12),
              _buildSpectrumBar(
                context,
                'Perceiving (P)',
                'Judging (J)',
                pj,
                VynkColors.gold,
                reduce,
              ),
              if (_stats.swipeHistory.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Recent Swipe History',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 10),
                ..._stats.swipeHistory.take(6).map((item) {
                  final name = (item['name'] ?? 'Member').toString();
                  final action = (item['action'] ?? 'like').toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: VynkColors.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: VynkColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          action == 'pass'
                              ? Icons.close_rounded
                              : (action == 'super'
                                  ? Icons.star_rounded
                                  : Icons.favorite_rounded),
                          size: 18,
                          color: action == 'pass'
                              ? VynkColors.pass
                              : (action == 'super'
                                  ? VynkColors.superLike
                                  : VynkColors.like),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          action.toUpperCase(),
                          style: GoogleFonts.outfit(
                            color: VynkColors.textMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricTile(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: VynkColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VynkColors.borderSubtle),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.outfit(
                color: VynkColors.textMuted,
                fontSize: 12,
              ),
            ),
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
