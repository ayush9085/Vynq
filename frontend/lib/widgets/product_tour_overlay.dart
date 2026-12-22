import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../motion.dart';
import '../services/api_service.dart';
import '../theme.dart';
import 'vynk_components.dart';

/// Persists first-session core tour & one-time contextual coach marks locally
/// and mirrors completion flags cleanly to `UserProfile.tour_state`.
class VynkTourController {
  VynkTourController._();
  static final VynkTourController instance = VynkTourController._();

  static const _prefKey = 'vynk_tour_state_v1';
  static const coreTourDoneKey = 'core_tour_done';
  static const tipDiscoverSwipe = 'tip_discover_swipe';
  static const tipChatActivities = 'tip_chat_activities';
  static const tipProfilePreview = 'tip_profile_preview';

  final ApiService _api = ApiService();
  final ValueNotifier<bool> showCoreTour = ValueNotifier<bool>(false);
  final ValueNotifier<Map<String, bool>> state =
      ValueNotifier<Map<String, bool>>({});

  bool _loaded = false;
  bool _coreTriggeredThisBoot = false;

  Future<void> init({Map<String, bool>? serverState}) async {
    final prefs = await SharedPreferences.getInstance();
    final merged = <String, bool>{};

    final rawList = prefs.getStringList(_prefKey) ?? const <String>[];
    for (final item in rawList) {
      merged[item] = true;
    }
    if (serverState != null) {
      for (final entry in serverState.entries) {
        if (entry.value) merged[entry.key] = true;
      }
    }

    state.value = merged;
    _loaded = true;

    final completedKeys = merged.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
    await prefs.setStringList(_prefKey, completedKeys);

    if (!_coreTriggeredThisBoot && merged[coreTourDoneKey] != true) {
      _coreTriggeredThisBoot = true;
      showCoreTour.value = true;
    }
  }

  bool isSeen(String key) => state.value[key] == true;

  Future<void> markSeen(String key, {bool syncRemote = true}) async {
    if (!_loaded) await init();
    final next = Map<String, bool>.from(state.value)..[key] = true;
    state.value = next;
    if (key == coreTourDoneKey) {
      showCoreTour.value = false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _prefKey,
        next.entries.where((e) => e.value).map((e) => e.key).toList(),
      );
    } catch (_) {}
    if (syncRemote) {
      unawaited(() async {
        try {
          await _api.updateProfile(tourState: {key: true});
        } catch (_) {}
      }());
    }
  }

  Future<void> requestCoreTourReplay() async {
    final next = Map<String, bool>.from(state.value)..remove(coreTourDoneKey);
    state.value = next;
    _coreTriggeredThisBoot = true;
    showCoreTour.value = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _prefKey,
        next.entries.where((e) => e.value).map((e) => e.key).toList(),
      );
    } catch (_) {}
    unawaited(_api.trackEvent('tour_replayed'));
  }

  Future<void> finishCoreTour({required bool skipped}) async {
    await markSeen(coreTourDoneKey);
    unawaited(
      _api.trackEvent(skipped ? 'tour_skipped' : 'tour_completed'),
    );
  }
}

class TourStepSpec {
  final int navTabIndex;
  final String title;
  final String description;
  final Rect? fallbackFraction;

  const TourStepSpec({
    required this.navTabIndex,
    required this.title,
    required this.description,
    this.fallbackFraction,
  });
}

/// Restrained dimmed-stage spotlight tour shown once for new sessions and
/// replayable from Settings -> Help.
class VynkProductTourOverlay extends StatefulWidget {
  final List<GlobalKey> navKeys;
  final void Function(int tabIndex) onSelectTab;
  final VoidCallback onClose;

  const VynkProductTourOverlay({
    super.key,
    required this.navKeys,
    required this.onSelectTab,
    required this.onClose,
  });

  @override
  State<VynkProductTourOverlay> createState() => _VynkProductTourOverlayState();
}

class _VynkProductTourOverlayState extends State<VynkProductTourOverlay> {
  static const List<TourStepSpec> _steps = [
    TourStepSpec(
      navTabIndex: 0,
      title: "Today's Top Pick",
      description:
          'Home highlights your strongest daily connection plus active conversations.',
      fallbackFraction: Rect.fromLTWH(0.06, 0.22, 0.88, 0.34),
    ),
    TourStepSpec(
      navTabIndex: 1,
      title: 'Discover with intention',
      description:
          'Swipe thoughtfully through curated profiles, or tap a card to explore their prompts and values.',
      fallbackFraction: Rect.fromLTWH(0.06, 0.14, 0.88, 0.56),
    ),
    TourStepSpec(
      navTabIndex: 1,
      title: 'Why you Vynk',
      description:
          'Tap any compatibility score to read clear reasons grounded in personality, interests, and lifestyle.',
      fallbackFraction: Rect.fromLTWH(0.08, 0.52, 0.52, 0.12),
    ),
    TourStepSpec(
      navTabIndex: 4,
      title: 'Preview & Settings',
      description:
          'Preview your profile exactly as others see it, add Values & Lifestyle, or open the menu for privacy controls.',
      fallbackFraction: Rect.fromLTWH(0.06, 0.16, 0.88, 0.22),
    ),
  ];

  int _stepIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSelectTab(_steps[_stepIndex].navTabIndex);
    });
  }

  Rect? _targetNavRect(int navIndex) {
    if (navIndex < 0 || navIndex >= widget.navKeys.length) return null;
    final ctx = widget.navKeys[navIndex].currentContext;
    final ro = ctx?.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize) return null;
    final offset = ro.localToGlobal(Offset.zero);
    return offset & ro.size;
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_stepIndex >= _steps.length - 1) {
      VynkTourController.instance.finishCoreTour(skipped: false);
      widget.onSelectTab(0);
      widget.onClose();
      return;
    }
    setState(() => _stepIndex++);
    widget.onSelectTab(_steps[_stepIndex].navTabIndex);
  }

  void _skip() {
    HapticFeedback.selectionClick();
    VynkTourController.instance.finishCoreTour(skipped: true);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_stepIndex];
    final size = MediaQuery.sizeOf(context);
    final navRect = _targetNavRect(step.navTabIndex);
    final spotlightRect = navRect?.inflate(6) ??
        (step.fallbackFraction != null
            ? Rect.fromLTWH(
                size.width * step.fallbackFraction!.left,
                size.height * step.fallbackFraction!.top,
                size.width * step.fallbackFraction!.width,
                size.height * step.fallbackFraction!.height,
              )
            : null);

    final reduce = VynkMotion.reduceMotion(context);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _SpotlightScrimPainter(hole: spotlightRect),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 16, 0),
                child: TextButton(
                  onPressed: _skip,
                  child: Text(
                    'Skip',
                    style: GoogleFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 82),
                child: AnimatedSwitcher(
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  child: Container(
                    key: ValueKey<int>(_stepIndex),
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: VynkColors.surface,
                      borderRadius: BorderRadius.circular(VynkRadii.lg),
                      border: Border.all(
                        color: VynkColors.textMuted.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${_stepIndex + 1} / ${_steps.length}',
                              style: VynkText.label(
                                context,
                                color: VynkColors.accentLight,
                              ),
                            ),
                            const Spacer(),
                            Row(
                              children: List.generate(_steps.length, (i) {
                                final active = i == _stepIndex;
                                return Container(
                                  width: active ? 16 : 6,
                                  height: 6,
                                  margin: const EdgeInsets.only(left: 4),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? VynkColors.primary
                                        : VynkColors.textMuted
                                            .withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          step.title,
                          style: VynkText.sectionHeading(context).copyWith(
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          step.description,
                          style: VynkText.body(
                            context,
                            color: VynkColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: VynkButton(
                                label: _stepIndex == _steps.length - 1
                                    ? 'Get started'
                                    : 'Next',
                                height: 44,
                                onPressed: _next,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  final Rect? hole;

  const _SpotlightScrimPainter({this.hole});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPath = Path()..addRect(Offset.zero & size);
    if (hole != null) {
      final holePath = Path()
        ..addRRect(RRect.fromRectAndRadius(hole!, const Radius.circular(14)));
      final combined =
          Path.combine(PathOperation.difference, bgPath, holePath);
      canvas.drawPath(
        combined,
        Paint()..color = Colors.black.withValues(alpha: 0.72),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(hole!, const Radius.circular(14)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = VynkColors.primary.withValues(alpha: 0.75),
      );
    } else {
      canvas.drawPath(
        bgPath,
        Paint()..color = Colors.black.withValues(alpha: 0.72),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) =>
      oldDelegate.hole != hole;
}

/// Quiet, one-time contextual coach mark banner displayed inline without popups.
class VynkContextualTipBanner extends StatelessWidget {
  final String tipKey;
  final String message;

  const VynkContextualTipBanner({
    super.key,
    required this.tipKey,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, bool>>(
      valueListenable: VynkTourController.instance.state,
      builder: (_, map, _) {
        if (map[tipKey] == true) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(VynkRadii.md),
            border: Border.all(color: VynkColors.borderSubtle),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.auto_awesome_outlined,
                size: 16,
                color: VynkColors.accentLight,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: VynkText.metadata(
                    context,
                    color: VynkColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 30),
                ),
                onPressed: () =>
                    VynkTourController.instance.markSeen(tipKey),
                child: const Text('Got it'),
              ),
            ],
          ),
        );
      },
    );
  }
}
