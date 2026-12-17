import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../theme.dart';
import '../../widgets/vynk_components.dart';

class ChemistryScreen extends StatefulWidget {
  const ChemistryScreen({super.key});

  @override
  State<ChemistryScreen> createState() => _ChemistryScreenState();
}

class _ChemistryScreenState extends State<ChemistryScreen> {
  final _api = ApiService();
  final _usernameCtrl = TextEditingController();
  String _mbti1 = 'ENFP';
  String _mbti2 = 'INTJ';
  int _swapCount = 0;
  bool _lookupLoading = false;
  String? _lookupError;
  MatchItem? _comparedUser;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookupByUsername() async {
    final q = _usernameCtrl.text.trim().replaceFirst(RegExp(r'^@+'), '');
    if (q.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      _lookupLoading = true;
      _lookupError = null;
    });
    try {
      final match = await _api.getUserByUsername(q);
      if (!mounted) return;
      setState(() {
        _lookupLoading = false;
        _comparedUser = match;
        if (_types.contains(match.mbti)) {
          _mbti2 = match.mbti;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lookupLoading = false;
        _lookupError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  final List<String> _types = const [
    'INTJ', 'INTP', 'ENTJ', 'ENTP',
    'INFJ', 'INFP', 'ENFJ', 'ENFP',
    'ISTJ', 'ISFJ', 'ESTJ', 'ESFJ',
    'ISTP', 'ISFP', 'ESTP', 'ESFP',
  ];

  void _swapTypes() {
    HapticFeedback.selectionClick();
    setState(() {
      final tmp = _mbti1;
      _mbti1 = _mbti2;
      _mbti2 = tmp;
      _swapCount++;
    });
  }

  Map<String, dynamic> _calculateChemistry(String type1, String type2) {
    if (type1 == type2) {
      return {
        'score': 85,
        'label': 'Mirror Compatibility',
        'emotional': 88,
        'communication': 82,
        'intellectual': 85,
        'conflict': 80,
        'summary':
            'You share identical cognitive functions. Great mutual understanding, but watch out for shared blind spots!',
        'tips': [
          'Encourage each other to step outside shared comfort zones.',
          'Divide decision-making so neither feels overwhelmed by identical habits.',
        ],
      };
    }

    final complementaryPairs = {
      'ENFP': ['INTJ', 'INFJ'],
      'INTJ': ['ENFP', 'ENTP'],
      'INFJ': ['ENFP', 'ENTP'],
      'ENTP': ['INFJ', 'INTJ'],
      'INFP': ['ENFJ', 'ENTJ'],
      'ENFJ': ['INFP', 'ISFP'],
    };

    final isHigh = (complementaryPairs[type1]?.contains(type2) ?? false) ||
        (complementaryPairs[type2]?.contains(type1) ?? false);

    if (isHigh) {
      return {
        'score': 96,
        'label': 'Golden Match ✨',
        'emotional': 95,
        'communication': 92,
        'intellectual': 98,
        'conflict': 90,
        'summary':
            'An ideal balance of introversion/extraversion and shared intuition. Deep emotional resonance and endless conversations!',
        'tips': [
          'Give the introverted partner quiet time to recharge.',
          'Explore creative ideas together—your brainstorms are electric!',
        ],
      };
    }

    int shared = 0;
    for (int i = 0; i < 4; i++) {
      if (type1[i] == type2[i]) shared++;
    }

    final score = 70 + (shared * 6);
    return {
      'score': score,
      'label': score >= 85 ? 'High Chemistry' : 'Balanced Dynamic',
      'emotional': 75 + (shared * 4),
      'communication': 70 + (shared * 5),
      'intellectual': 78 + (shared * 3),
      'conflict': 72 + (shared * 4),
      'summary':
          'A unique blend of distinct perspectives. You challenge each other to grow in complementary ways.',
      'tips': [
        'Active listening will bridge any communication differences.',
        'Celebrate your individual strengths rather than comparing habits.',
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final result = _calculateChemistry(_mbti1, _mbti2);
    final score = result['score'] as int;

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
          'MBTI Chemistry Calculator',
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
          children: [
            VynkGlassCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Compare with @username',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _usernameCtrl,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontSize: 14,
                          ),
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _lookupByUsername(),
                          decoration: const InputDecoration(
                            hintText: 'Enter @username to compare',
                            prefixIcon: Icon(Icons.alternate_email_rounded, size: 18),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 88,
                        child: VynkButton(
                          label: 'Check',
                          height: 46,
                          loading: _lookupLoading,
                          onPressed: _lookupByUsername,
                        ),
                      ),
                    ],
                  ),
                  if (_lookupError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _lookupError!,
                      style: GoogleFonts.outfit(
                        color: VynkColors.nope,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (_comparedUser != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_comparedUser!.name} (@${_comparedUser!.username ?? _usernameCtrl.text.trim()}) · ${_comparedUser!.mbti}',
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _comparedUser!.sharedInterests.isNotEmpty
                                ? 'Live match: ${_comparedUser!.compatibilityScore.toStringAsFixed(0)}% · Shared: ${_comparedUser!.sharedInterests.join(', ')}'
                                : 'Live compatibility: ${_comparedUser!.compatibilityScore.toStringAsFixed(0)}%',
                            style: GoogleFonts.outfit(
                              color: VynkColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            VynkGlassCard(
              padding: const EdgeInsets.all(18),
              borderRadius: 22,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'YOUR TYPE',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _mbti1,
                          dropdownColor: VynkColors.cardElevated,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded,
                              color: VynkColors.primary),
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            fillColor: VynkColors.surfaceLight,
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  BorderSide(color: VynkColors.borderSubtle),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  BorderSide(color: VynkColors.borderSubtle),
                            ),
                          ),
                          items: _types
                              .map((t) =>
                                  DropdownMenuItem(value: t, child: Text(t)))
                              .toList(),
                          onChanged: (val) => setState(() => _mbti1 = val!),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8, right: 8, top: 20),
                    child: Semantics(
                      button: true,
                      label: 'Swap personality types',
                      child: Tooltip(
                        message: 'Swap types',
                        child: VynkScaleTap(
                          onTap: _swapTypes,
                          child: AnimatedRotation(
                            turns: _swapCount * 0.5,
                            duration:
                                VynkMotion.resolve(context, VynkMotion.normal),
                            curve: VynkMotion.easeOut,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: VynkColors.surfaceLight,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: VynkColors.borderSubtle),
                              ),
                              child: const Icon(
                                Icons.swap_horiz_rounded,
                                color: VynkColors.primary,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PARTNER TYPE',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _mbti2,
                          dropdownColor: VynkColors.cardElevated,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded,
                              color: VynkColors.accentLight),
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            fillColor: VynkColors.surfaceLight,
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  BorderSide(color: VynkColors.borderSubtle),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  BorderSide(color: VynkColors.borderSubtle),
                            ),
                          ),
                          items: _types
                              .map((t) =>
                                  DropdownMenuItem(value: t, child: Text(t)))
                              .toList(),
                          onChanged: (val) => setState(() => _mbti2 = val!),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Main Score Hero Card with rolling counter
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                gradient: VynkColors.heroGradient,
                borderRadius: BorderRadius.circular(28),
                boxShadow: VynkColors.primaryGlow(opacity: 0.32),
              ),
              child: Column(
                children: [
                  VynkAnimatedCounter(
                    value: score,
                    suffix: '%',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 56,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: VynkMotion.resolve(context, VynkMotion.fast),
                    child: Text(
                      result['label'] as String,
                      key: ValueKey(result['label']),
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AnimatedSwitcher(
                    duration: VynkMotion.resolve(context, VynkMotion.normal),
                    child: Text(
                      result['summary'] as String,
                      key: ValueKey(result['summary']),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Chemistry Dimensions',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(height: 14),

            _buildMetricBar(context, 'Emotional Connection',
                result['emotional'] as int, VynkColors.primary),
            const SizedBox(height: 10),
            _buildMetricBar(context, 'Communication Flow',
                result['communication'] as int, VynkColors.accentLight),
            const SizedBox(height: 10),
            _buildMetricBar(context, 'Intellectual Spark',
                result['intellectual'] as int, VynkColors.gold),
            const SizedBox(height: 10),
            _buildMetricBar(context, 'Conflict Resolution',
                result['conflict'] as int, VynkColors.success),
            const SizedBox(height: 24),

            VynkGlassCard(
              padding: const EdgeInsets.all(20),
              borderRadius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lightbulb_rounded,
                          color: VynkColors.gold, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        'Dating Advice & Tips',
                        style: GoogleFonts.outfit(
                          color: VynkColors.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ...(result['tips'] as List<String>).map(
                    (tip) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ',
                              style: TextStyle(
                                  color: VynkColors.primary,
                                  fontSize: 18,
                                  height: 1.2)),
                          Expanded(
                            child: Text(
                              tip,
                              style: GoogleFonts.outfit(
                                color: VynkColors.textSecondary,
                                fontSize: 14,
                                height: 1.4,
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
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricBar(
    BuildContext context,
    String label,
    int val,
    Color accentColor,
  ) {
    final target = val / 100.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VynkColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VynkColors.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              VynkAnimatedCounter(
                value: val,
                suffix: '%',
                style: GoogleFonts.outfit(
                  color: accentColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: target, end: target),
              duration: VynkMotion.resolve(context, VynkMotion.normal),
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
