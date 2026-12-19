import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../theme.dart';
import '../../widgets/vynk_components.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _api = ApiService();

  final _age = TextEditingController();
  String _gender = 'Prefer not to say';
  final List<String> _selectedInterests = [];

  final Map<String, TextEditingController> _responseControllers = {
    '1': TextEditingController(),
    '2': TextEditingController(),
    '3': TextEditingController(),
    '4': TextEditingController(),
    '5': TextEditingController(),
    '6': TextEditingController(),
    '7': TextEditingController(),
    '8': TextEditingController(),
  };

  int _step = 0;
  bool _stepForward = true;
  bool _loading = false;
  bool _success = false;
  String? _error;

  static const _totalSteps = 5;

  static const _interestData = <(String, String)>[
    ('🎵', 'Music'),
    ('✈️', 'Travel'),
    ('💪', 'Fitness'),
    ('🎮', 'Gaming'),
    ('📚', 'Books'),
    ('☕', 'Coffee'),
    ('🎨', 'Art'),
    ('🎬', 'Movies'),
    ('🌿', 'Nature'),
    ('💻', 'Coding'),
    ('🍳', 'Cooking'),
    ('📷', 'Photography'),
    ('🧘', 'Yoga'),
    ('🎭', 'Theater'),
    ('🐶', 'Pets'),
  ];

  @override
  void dispose() {
    _age.dispose();
    for (final c in _responseControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _nextStep() {
    setState(() => _error = null);
    if (_step == 0) {
      final parsedAge = int.tryParse(_age.text.trim());
      if (parsedAge == null || parsedAge < 18 || parsedAge > 99) {
        setState(() => _error = 'Please enter a valid age (18–99)');
        return;
      }
    } else if (_step == 1) {
      if (_selectedInterests.isEmpty) {
        setState(() => _error = 'Select at least one interest to continue');
        return;
      }
    }

    if (_step < _totalSteps - 1) {
      HapticFeedback.selectionClick();
      setState(() {
        _stepForward = true;
        _step += 1;
      });
    } else {
      _submit();
    }
  }

  void _prevStep() {
    if (_step <= 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _stepForward = false;
      _step -= 1;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final parsedAge = int.tryParse(_age.text.trim());
    if (parsedAge == null || parsedAge < 18 || parsedAge > 99) {
      setState(() {
        _stepForward = false;
        _step = 0;
        _error = 'Please enter a valid age (18–99)';
      });
      return;
    }
    if (_selectedInterests.isEmpty) {
      setState(() {
        _stepForward = false;
        _step = 1;
        _error = 'Select at least one interest';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final responses = <String, String>{};
      for (final entry in _responseControllers.entries) {
        if (entry.value.text.trim().isNotEmpty) {
          responses[entry.key] = entry.value.text.trim();
        }
      }

      final MbtiResult result = await _api.completeOnboarding(
        age: parsedAge,
        gender: _gender,
        interests: _selectedInterests,
        responses: responses,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _success = true;
      });
      await Future<void>.delayed(VynkMotion.confirmPause);
      if (mounted) context.go('/analysis', extra: result);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final reduce = VynkMotion.reduceMotion(context);
    final pages = [
      _buildStepBasicInfo(),
      _buildStepInterests(),
      _buildStepPersonality1(),
      _buildStepPersonality2(),
      _buildStepPersonality3(),
    ];

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        title: Text(
          'Step ${_step + 1} of $_totalSteps',
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: VynkColors.textSecondary,
          ),
        ),
        leadingWidth: 64,
        leading: (_step > 0 || Navigator.of(context).canPop())
            ? Padding(
                padding: const EdgeInsets.only(left: 12),
                child: VynkBackButton(
                  onPressed: _step > 0
                      ? _prevStep
                      : () => Navigator.of(context).maybePop(),
                ),
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Smooth Segmented Progress Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Row(
                children: List.generate(_totalSteps, (index) {
                  final isDone = index <= _step;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: VynkMotion.resolve(context, VynkMotion.normal),
                      curve: VynkMotion.easeOut,
                      height: 5,
                      margin: EdgeInsets.only(
                          right: index == _totalSteps - 1 ? 0 : 6),
                      decoration: BoxDecoration(
                        gradient: isDone ? VynkColors.heroGradient : null,
                        color: isDone ? null : VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  );
                }),
              ),
            ),
            AnimatedSwitcher(
              duration: VynkMotion.resolve(context, VynkMotion.fast),
              switchInCurve: VynkMotion.easeOut,
              switchOutCurve: VynkMotion.easeIn,
              child: _error != null
                  ? Semantics(
                      liveRegion: true,
                      child: Padding(
                        key: ValueKey(_error),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 6),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: VynkColors.nope.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: VynkColors.nope.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline_rounded,
                                  size: 18, color: VynkColors.nope),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.nope,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: VynkMotion.resolve(context, VynkMotion.medium),
                switchInCurve: VynkMotion.easeOut,
                switchOutCurve: VynkMotion.easeIn,
                transitionBuilder: (child, animation) {
                  if (reduce) return child;
                  final isIncoming = child.key == ValueKey(_step);
                  final offsetDir = _stepForward ? 0.06 : -0.06;
                  final begin = isIncoming
                      ? Offset(offsetDir, 0)
                      : Offset(-offsetDir, 0);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: begin,
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: pages[_step],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: VynkButton(
                onPressed: (_loading || _success) ? null : _nextStep,
                loading: _loading,
                success: _success,
                successLabel: 'Ready',
                label: _step < _totalSteps - 1
                    ? 'Continue'
                    : 'Calculate Personality Match ✨',
                icon: _step < _totalSteps - 1
                    ? Icons.arrow_forward_rounded
                    : Icons.auto_awesome_rounded,
                variant: VynkButtonVariant.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBasicInfo() {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader(
            '👋',
            'Tell us about you',
            'The basics to get started. Personality and compatibility will do the rest.',
          ),
          const SizedBox(height: 28),
          VynkGlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Age',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: VynkColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _age,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  style: TextStyle(
                      color: VynkColors.textPrimary, fontSize: 16),
                  decoration: const InputDecoration(
                    hintText: 'Enter your age (e.g. 22)',
                    prefixIcon: Icon(Icons.cake_outlined),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Gender Identity',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: VynkColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _gender,
                  isExpanded: true,
                  dropdownColor: VynkColors.surface,
                  style: TextStyle(
                      color: VynkColors.textPrimary, fontSize: 15),
                  items: const [
                    DropdownMenuItem(value: 'Male', child: Text('Male')),
                    DropdownMenuItem(value: 'Female', child: Text('Female')),
                    DropdownMenuItem(
                        value: 'Non-binary', child: Text('Non-binary')),
                    DropdownMenuItem(value: 'Other', child: Text('Other')),
                    DropdownMenuItem(
                      value: 'Prefer not to say',
                      child: Text('Prefer not to say'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _gender = value ?? 'Prefer not to say'),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.people_outline),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepInterests() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader(
            '🎯',
            'What are you into?',
            'Select your passions and hobbies. These power shared interests on profiles.',
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _interestData.map((item) {
              final selected =
                  _selectedInterests.contains(item.$2.toLowerCase());
              return Semantics(
                button: true,
                selected: selected,
                label: item.$2,
                child: VynkScaleTap(
                  onTap: () {
                    setState(() {
                      final val = item.$2.toLowerCase();
                      if (selected) {
                        _selectedInterests.remove(val);
                      } else {
                        _selectedInterests.add(val);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: VynkMotion.resolve(context, VynkMotion.fast),
                    curve: VynkMotion.easeOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? VynkColors.primary.withValues(alpha: 0.18)
                          : VynkColors.surfaceLight.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: selected
                            ? VynkColors.primary
                            : Colors.white.withValues(alpha: 0.08),
                        width: selected ? 1.5 : 1,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color:
                                    VynkColors.primary.withValues(alpha: 0.25),
                                blurRadius: 12,
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(item.$1, style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 8),
                        Text(
                          item.$2,
                          style: GoogleFonts.outfit(
                            color: selected
                                ? Colors.white
                                : VynkColors.textSecondary,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: VynkColors.accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: VynkColors.accent.withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: VynkColors.accentLight,
                ),
                const SizedBox(width: 10),
                VynkAnimatedCounter(
                  value: _selectedInterests.length,
                  style: GoogleFonts.outfit(
                    color: VynkColors.accentLight,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'selected — highlighted when you share them with a match.',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepPersonality1() {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader(
            '🧠',
            'Energy & Social Style',
            'Answer naturally. These questions measure the Extraversion vs. Introversion spectrum.',
          ),
          const SizedBox(height: 12),
          _axisHint('E/I Spectrum',
              'Extraversion (Social Energy) vs. Introversion (Solitary Recharge)'),
          const SizedBox(height: 18),
          _promptCard(
            '1',
            '☀️ Describe your ideal weekend.',
            'Do you recharge around people or in quiet solitude?',
          ),
          _promptCard(
            '2',
            '🤝 Do you prefer collaborating in teams or working solo?',
            'What energizes your focus and creativity?',
          ),
        ],
      ),
    );
  }

  Widget _buildStepPersonality2() {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader(
            '💡',
            'How You Think & Decide',
            'These questions analyze how you take in information and evaluate options.',
          ),
          const SizedBox(height: 12),
          _axisHint(
              'S/N + T/F', 'Sensing / Intuition  •  Thinking / Feeling'),
          const SizedBox(height: 18),
          _promptCard(
            '3',
            '⚡ How do you make tough decisions under pressure?',
            'Do you prioritize cold logic or instinctive empathy?',
          ),
          _promptCard(
            '4',
            '❤️ How do you approach disagreements with close friends?',
            'Do you analyze the facts or focus on feelings first?',
          ),
          _promptCard(
            '5',
            '🔥 What drives your ambition most?',
            'Strategic achievement or personal values & purpose?',
          ),
        ],
      ),
    );
  }

  Widget _buildStepPersonality3() {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader(
            '🎯',
            'Lifestyle & Spontaneity',
            'Final prompts to determine your Judging vs. Perceiving orientation.',
          ),
          const SizedBox(height: 12),
          _axisHint('J/P Spectrum',
              'Judging (Structure & Plans) vs. Perceiving (Flexibility & Flow)'),
          const SizedBox(height: 18),
          _promptCard(
            '6',
            '📋 How do you usually approach your weekly schedule?',
            'Structured calendar or spontaneous flow?',
          ),
          _promptCard(
            '7',
            '🌍 Would you rather book a trip with an itinerary or improvise?',
            'How do you like to navigate the unknown?',
          ),
          _promptCard(
            '8',
            '✨ What kind of energy in another person attracts you most?',
            'What vibe feels like a true match to yours?',
          ),
        ],
      ),
    );
  }

  Widget _stepHeader(String emoji, String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 34)),
        const SizedBox(height: 10),
        ShaderMask(
          shaderCallback: (bounds) =>
              VynkColors.heroGradient.createShader(bounds),
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: GoogleFonts.outfit(
            color: VynkColors.textSecondary,
            fontSize: 14,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _axisHint(String axis, String description) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: VynkColors.surfaceLight.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: VynkColors.accent.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: VynkColors.accent.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              axis,
              style: GoogleFonts.outfit(
                color: VynkColors.accentLight,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              description,
              style: GoogleFonts.outfit(
                color: VynkColors.textMuted,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _promptCard(String id, String title, String hint) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w700,
              color: VynkColors.textPrimary,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hint,
            style: GoogleFonts.outfit(
              color: VynkColors.textMuted,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _responseControllers[id],
            maxLines: 3,
            style: TextStyle(
              color: VynkColors.textPrimary,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: 'Share your thoughts...',
              filled: true,
              fillColor: VynkColors.background.withValues(alpha: 0.6),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
        ],
      ),
    );
  }
}
