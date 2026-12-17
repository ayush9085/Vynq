import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../theme.dart';
import '../../widgets/vynk_components.dart';

class AnalysisScreen extends StatefulWidget {
  final MbtiResult result;

  const AnalysisScreen({super.key, required this.result});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen>
    with TickerProviderStateMixin {
  late AnimationController _ringController;

  bool _analyzing = true;
  int _analysisPhase = 0;
  double _analysisProgress = 0;
  Timer? _phaseTimer;
  Timer? _progressTimer;
  bool _started = false;

  static const _analysisSteps = [
    ('Tokenizing response corpus...', Icons.text_fields_rounded),
    ('Extracting cognitive indicators...', Icons.psychology_outlined),
    ('Analyzing Extraversion vs. Introversion...', Icons.group_outlined),
    ('Evaluating Sensing vs. Intuition traits...', Icons.lightbulb_outline),
    ('Mapping Thinking vs. Feeling orientation...', Icons.balance_rounded),
    ('Scoring Judging vs. Perceiving patterns...', Icons.calendar_today_outlined),
    ('Computing baseline confidence scores...', Icons.insights_rounded),
    ('Finalizing your Vynk personality profile...', Icons.auto_awesome_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (VynkMotion.reduceMotion(context)) {
        _ringController.value = 0.25;
        _analyzing = false;
      } else {
        _ringController.repeat();
        _startAnalysisFlow();
      }
    }
  }

  @override
  void dispose() {
    _ringController.dispose();
    _phaseTimer?.cancel();
    _progressTimer?.cancel();
    super.dispose();
  }

  void _startAnalysisFlow() {
    _progressTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final target = (_analysisPhase + 1) / _analysisSteps.length;
      setState(() {
        _analysisProgress += (target - _analysisProgress) * 0.14;
        if (_analysisProgress > 0.99) _analysisProgress = 1.0;
      });
    });

    _phaseTimer = Timer.periodic(const Duration(milliseconds: 450), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_analysisPhase < _analysisSteps.length - 1) {
        setState(() => _analysisPhase++);
      } else {
        timer.cancel();
        _progressTimer?.cancel();
        Future<void>.delayed(const Duration(milliseconds: 300), () {
          if (mounted) setState(() => _analyzing = false);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: VynkMotion.resolve(context, VynkMotion.slow),
          switchInCurve: VynkMotion.easeOut,
          switchOutCurve: VynkMotion.easeIn,
          child: _analyzing
              ? _buildAnalyzingPhase()
              : _buildResultPhase(),
        ),
      ),
    );
  }

  Widget _buildAnalyzingPhase() {
    final step = _analysisSteps[_analysisPhase];
    return Center(
      key: const ValueKey('analyzing'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _ringController,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _ringController.value * 2 * pi,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: SweepGradient(
                              colors: [
                                VynkColors.primary,
                                VynkColors.accent,
                                Colors.transparent,
                                VynkColors.accent,
                                VynkColors.primary,
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: VynkColors.background,
                    ),
                    child: VynkMorphIcon(
                      icon: step.$2,
                      size: 42,
                      color: VynkColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            ShaderMask(
              shaderCallback: (bounds) =>
                  VynkColors.heroGradient.createShader(bounds),
              child: Text(
                'Personality Synthesis',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Analyzing your language patterns & cognitive styles',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: VynkColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: _analysisProgress,
                minHeight: 8,
                backgroundColor: VynkColors.surfaceLight,
                valueColor: const AlwaysStoppedAnimation(VynkColors.primary),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${(_analysisProgress * 100).toStringAsFixed(0)}%',
                  style: GoogleFonts.outfit(
                    color: VynkColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${widget.result.tokensAnalyzed} tokens examined',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            AnimatedSwitcher(
              duration: VynkMotion.resolve(context, VynkMotion.fast),
              child: Container(
                key: ValueKey(_analysisPhase),
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: VynkColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: VynkColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: VynkColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        step.$1,
                        style: GoogleFonts.outfit(
                          color: VynkColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultPhase() {
    final confidence = widget.result.confidence;
    final axes = widget.result.axisScores;
    final reduce = VynkMotion.reduceMotion(context);

    Widget badge = SizedBox(
      width: 170,
      height: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ringController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _ringController.value * 2 * pi,
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        VynkColors.primary,
                        VynkColors.accent,
                        VynkColors.primary.withValues(alpha: 0.1),
                        VynkColors.accent,
                        VynkColors.primary,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: VynkColors.background,
            ),
            child: Center(
              child: ShaderMask(
                shaderCallback: (bounds) =>
                    VynkColors.heroGradient.createShader(bounds),
                child: Text(
                  widget.result.mbti,
                  style: GoogleFonts.outfit(
                    fontSize: 46,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!reduce) {
      badge = badge
          .animate()
          .fadeIn(duration: VynkMotion.slow, curve: VynkMotion.easeOut)
          .scale(
            begin: const Offset(0.85, 0.85),
            curve: VynkMotion.matchSpring,
          );
    }

    return SingleChildScrollView(
      key: const ValueKey('result'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              const SizedBox(height: 16),
              badge,
              const SizedBox(height: 18),
              if (widget.result.typeDescription.isNotEmpty)
                Text(
                  widget.result.typeDescription,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: VynkColors.textPrimary,
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                'Personality Profile Ready',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: VynkColors.textMuted,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _StatTile(
                    label: 'Tokens Analyzed',
                    value: '${widget.result.tokensAnalyzed}',
                    icon: Icons.text_snippet_outlined,
                  ),
                  const SizedBox(width: 10),
                  _StatTile(
                    label: 'Keywords Detected',
                    value: '${widget.result.totalKeywords}',
                    icon: Icons.key_rounded,
                  ),
                  const SizedBox(width: 10),
                  _StatTile(
                    label: 'Confidence',
                    value: '${(confidence * 100).toStringAsFixed(0)}%',
                    icon: Icons.bolt_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Cognitive Dimension Breakdown',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: VynkColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ..._buildAxisCards(axes, reduce),
              const SizedBox(height: 16),
              if (widget.result.message.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: VynkColors.surfaceLight.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Text(
                    widget.result.message,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
              const SizedBox(height: 28),
              VynkButton(
                label: 'Discover Matches',
                onPressed: () => context.go('/home'),
                icon: Icons.explore_rounded,
                variant: VynkButtonVariant.primary,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildAxisCards(Map<String, dynamic> axes, bool reduce) {
    final axisLabels = {
      'E/I': ('E', 'I', 'Extraversion', 'Introversion', VynkColors.superLike),
      'N/S': ('N', 'S', 'Intuition', 'Sensing', VynkColors.accentLight),
      'T/F': ('T', 'F', 'Thinking', 'Feeling', VynkColors.primary),
      'J/P': ('J', 'P', 'Judging', 'Perceiving', VynkColors.gold),
    };

    return axisLabels.entries.toList().asMap().entries.map((entry) {
      final i = entry.key;
      final axisKey = entry.value.key;
      final labels = entry.value.value;
      final data = axes[axisKey] as Map<String, dynamic>?;

      final leftPct = data?['${labels.$1}_pct'] as num? ?? 50;
      final rightPct = data?['${labels.$2}_pct'] as num? ?? 50;
      final dominant = data?['dominant'] as String? ?? labels.$1;
      final desc = data?['dominant_description'] as String? ?? '';
      final target = (leftPct / 100).clamp(0.0, 1.0);

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: labels.$5.withValues(alpha: 0.18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: labels.$5.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    dominant,
                    style: GoogleFonts.outfit(
                      color: labels.$5,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${labels.$3} vs ${labels.$4}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '${labels.$1} ${leftPct.toStringAsFixed(0)}%',
                  style: GoogleFonts.outfit(
                    color:
                        dominant == labels.$1 ? labels.$5 : VynkColors.textMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                Text(
                  '${rightPct.toStringAsFixed(0)}% ${labels.$2}',
                  style: GoogleFonts.outfit(
                    color:
                        dominant == labels.$2 ? labels.$5 : VynkColors.textMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: reduce ? target : 0.5, end: target),
                duration: VynkMotion.resolve(
                  context,
                  Duration(milliseconds: 600 + i * 90),
                ),
                curve: VynkMotion.easeOut,
                builder: (context, value, _) {
                  return Stack(
                    children: [
                      Container(
                        height: 7,
                        decoration: BoxDecoration(
                          color: VynkColors.surfaceLight,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          height: 7,
                          decoration: BoxDecoration(
                            color: labels.$5,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            if (desc.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                desc,
                style: GoogleFonts.outfit(
                  color: VynkColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      );
    }).toList();
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: VynkColors.primaryLight, size: 20),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w900,
                color: VynkColors.textPrimary,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                color: VynkColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
