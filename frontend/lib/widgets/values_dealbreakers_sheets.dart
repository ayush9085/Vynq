import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme.dart';

class ValueFieldOption {
  final String code;
  final String label;

  const ValueFieldOption(this.code, this.label);
}

class ValueFieldDef {
  final String key;
  final String group;
  final String label;
  final List<ValueFieldOption> options;

  const ValueFieldDef({
    required this.key,
    required this.group,
    required this.label,
    required this.options,
  });
}

const List<ValueFieldDef> vynkValueFields = [
  ValueFieldDef(
    key: 'comms_style',
    group: 'Communication',
    label: 'Communication style',
    options: [
      ValueFieldOption('direct', 'Direct'),
      ValueFieldOption('balanced', 'Balanced'),
      ValueFieldOption('gentle', 'Gentle'),
    ],
  ),
  ValueFieldDef(
    key: 'texting_freq',
    group: 'Communication',
    label: 'Texting cadence',
    options: [
      ValueFieldOption('light', 'Light'),
      ValueFieldOption('steady', 'Steady'),
      ValueFieldOption('frequent', 'Frequent'),
    ],
  ),
  ValueFieldDef(
    key: 'comms_channel',
    group: 'Communication',
    label: 'Calls vs texting',
    options: [
      ValueFieldOption('text', 'Prefer text'),
      ValueFieldOption('balanced', 'Balanced'),
      ValueFieldOption('calls', 'Love calls'),
    ],
  ),
  ValueFieldDef(
    key: 'conflict_style',
    group: 'Communication',
    label: 'Working through tension',
    options: [
      ValueFieldOption('talk_now', 'Talk soon'),
      ValueFieldOption('flexible', 'Depends'),
      ValueFieldOption('cool_off_first', 'Cool off first'),
    ],
  ),
  ValueFieldDef(
    key: 'social_energy',
    group: 'Social & Rhythm',
    label: 'Social energy',
    options: [
      ValueFieldOption('homebody', 'Homebody'),
      ValueFieldOption('balanced', 'Balanced'),
      ValueFieldOption('social', 'Highly social'),
    ],
  ),
  ValueFieldDef(
    key: 'planning_style',
    group: 'Social & Rhythm',
    label: 'Plans & spontaneity',
    options: [
      ValueFieldOption('spontaneous', 'Spontaneous'),
      ValueFieldOption('balanced', 'Balanced'),
      ValueFieldOption('planner', 'Planner'),
    ],
  ),
  ValueFieldDef(
    key: 'affection_style',
    group: 'Social & Rhythm',
    label: 'Affection',
    options: [
      ValueFieldOption('private', 'Private'),
      ValueFieldOption('balanced', 'Balanced'),
      ValueFieldOption('expressive', 'Expressive'),
    ],
  ),
  ValueFieldDef(
    key: 'sleep_schedule',
    group: 'Social & Rhythm',
    label: 'Daily rhythm',
    options: [
      ValueFieldOption('early_bird', 'Early bird'),
      ValueFieldOption('flexible', 'Flexible'),
      ValueFieldOption('night_owl', 'Night owl'),
    ],
  ),
  ValueFieldDef(
    key: 'smoking',
    group: 'Lifestyle',
    label: 'Smoking',
    options: [
      ValueFieldOption('no', 'Non-smoker'),
      ValueFieldOption('socially', 'Socially'),
      ValueFieldOption('yes', 'Smoker'),
    ],
  ),
  ValueFieldDef(
    key: 'drinking',
    group: 'Lifestyle',
    label: 'Drinking',
    options: [
      ValueFieldOption('no', 'No alcohol'),
      ValueFieldOption('socially', 'Socially'),
      ValueFieldOption('regularly', 'Regularly'),
    ],
  ),
  ValueFieldDef(
    key: 'fitness',
    group: 'Lifestyle',
    label: 'Activity level',
    options: [
      ValueFieldOption('active', 'Active'),
      ValueFieldOption('moderate', 'Moderate'),
      ValueFieldOption('relaxed', 'Relaxed'),
    ],
  ),
  ValueFieldDef(
    key: 'pets',
    group: 'Lifestyle',
    label: 'Pets',
    options: [
      ValueFieldOption('love_pets', 'Love pets'),
      ValueFieldOption('open', 'Open'),
      ValueFieldOption('no_pets', 'Prefer no pets'),
    ],
  ),
  ValueFieldDef(
    key: 'diet',
    group: 'Lifestyle',
    label: 'Diet',
    options: [
      ValueFieldOption('veg', 'Vegetarian'),
      ValueFieldOption('non_veg', 'Non-veg'),
      ValueFieldOption('vegan', 'Vegan'),
      ValueFieldOption('flexible', 'Everything'),
    ],
  ),
  ValueFieldDef(
    key: 'family_plans',
    group: 'Relationship',
    label: 'Future family',
    options: [
      ValueFieldOption('want_kids', 'Want kids'),
      ValueFieldOption('open', 'Open'),
      ValueFieldOption('dont_want', "Don't want kids"),
    ],
  ),
  ValueFieldDef(
    key: 'relationship_pace',
    group: 'Relationship',
    label: 'Pacing',
    options: [
      ValueFieldOption('slow', 'Slow & steady'),
      ValueFieldOption('natural', 'Let it unfold'),
      ValueFieldOption('intentional', 'Intentional'),
    ],
  ),
];

const List<ValueFieldDef> vynkDealbreakerFields = [
  ValueFieldDef(
    key: 'smoking',
    group: 'Dealbreakers',
    label: 'Smoking',
    options: [
      ValueFieldOption('no', 'Non-smoker'),
      ValueFieldOption('socially', 'Socially'),
      ValueFieldOption('yes', 'Smoker'),
    ],
  ),
  ValueFieldDef(
    key: 'drinking',
    group: 'Dealbreakers',
    label: 'Drinking',
    options: [
      ValueFieldOption('no', 'No alcohol'),
      ValueFieldOption('socially', 'Socially'),
      ValueFieldOption('regularly', 'Regularly'),
    ],
  ),
  ValueFieldDef(
    key: 'family_plans',
    group: 'Dealbreakers',
    label: 'Future family',
    options: [
      ValueFieldOption('want_kids', 'Want kids'),
      ValueFieldOption('open', 'Open'),
      ValueFieldOption('dont_want', "Don't want kids"),
    ],
  ),
  ValueFieldDef(
    key: 'intent',
    group: 'Dealbreakers',
    label: 'Dating intention',
    options: [
      ValueFieldOption('Long-term', 'Long-term'),
      ValueFieldOption('Open to see', 'Open to see'),
      ValueFieldOption('Short-term', 'Short-term'),
      ValueFieldOption('New friends', 'New friends'),
    ],
  ),
  ValueFieldDef(
    key: 'comms_style',
    group: 'Dealbreakers',
    label: 'Communication style',
    options: [
      ValueFieldOption('direct', 'Direct'),
      ValueFieldOption('balanced', 'Balanced'),
      ValueFieldOption('gentle', 'Gentle'),
    ],
  ),
];

String formatValueLabel(String key, String code) {
  for (final f in vynkValueFields) {
    if (f.key == key) {
      for (final o in f.options) {
        if (o.code == code) return o.label;
      }
    }
  }
  return code;
}

List<MapEntry<String, String>> formatValuesLifestyleEntries(
  Map<String, String> values,
) {
  final out = <MapEntry<String, String>>[];
  for (final f in vynkValueFields) {
    final code = values[f.key];
    if (code == null || code.isEmpty) continue;
    out.add(MapEntry(f.label, formatValueLabel(f.key, code)));
  }
  return out;
}

Future<Map<String, String>?> showValuesLifestyleSheet(
  BuildContext context, {
  required Map<String, String> initialValues,
  required Future<void> Function(Map<String, String> updated) onSave,
}) {
  return showModalBottomSheet<Map<String, String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ValuesLifestyleSheet(
      initialValues: initialValues,
      onSave: onSave,
    ),
  );
}

class _ValuesLifestyleSheet extends StatefulWidget {
  final Map<String, String> initialValues;
  final Future<void> Function(Map<String, String> updated) onSave;

  const _ValuesLifestyleSheet({
    required this.initialValues,
    required this.onSave,
  });

  @override
  State<_ValuesLifestyleSheet> createState() => _ValuesLifestyleSheetState();
}

class _ValuesLifestyleSheetState extends State<_ValuesLifestyleSheet> {
  late final Map<String, String> _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = Map<String, String>.from(widget.initialValues);
  }

  Future<void> _handleSave() async {
    setState(() => _saving = true);
    try {
      await widget.onSave(_draft);
      if (mounted) Navigator.of(context).pop(_draft);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String>[];
    for (final f in vynkValueFields) {
      if (!groups.contains(f.group)) groups.add(f.group);
    }

    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.94,
        minChildSize: 0.55,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: VynkColors.textMuted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Values & Lifestyle',
                          style: VynkText.screenTitle(context),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Helps refine compatibility beyond MBTI. Share as much as you want.',
                          style: VynkText.metadata(context),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : _handleSave,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            'Save',
                            style: GoogleFonts.outfit(
                              color: VynkColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            Divider(color: VynkColors.borderSubtle, height: 1),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  for (final group in groups) ...[
                    Text(
                      group.toUpperCase(),
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: VynkColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final field
                        in vynkValueFields.where((f) => f.group == group)) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              field.label,
                              style: VynkText.body(
                                context,
                                color: VynkColors.textPrimary,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: VynkColors.surfaceLight,
                                borderRadius: BorderRadius.circular(VynkRadii.md),
                                border: Border.all(color: VynkColors.borderSubtle),
                              ),
                              child: Row(
                                children: field.options.map((opt) {
                                  final selected = _draft[field.key] == opt.code;
                                  return Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          if (selected) {
                                            _draft.remove(field.key);
                                          } else {
                                            _draft[field.key] = opt.code;
                                          }
                                        });
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 160),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 9,
                                          horizontal: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? VynkColors.surface
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            VynkRadii.sm,
                                          ),
                                          border: selected
                                              ? Border.all(
                                                  color: VynkColors.primary
                                                      .withValues(alpha: 0.45),
                                                )
                                              : null,
                                        ),
                                        child: Text(
                                          opt.label,
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.outfit(
                                            fontSize: 12,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: selected
                                                ? VynkColors.textPrimary
                                                : VynkColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<Map<String, dynamic>?> showDealbreakersSheet(
  BuildContext context, {
  required Map<String, dynamic> initialDealbreakers,
  required Future<void> Function(Map<String, dynamic> updated) onSave,
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _DealbreakersSheet(
      initialDealbreakers: initialDealbreakers,
      onSave: onSave,
    ),
  );
}

class _DealbreakersSheet extends StatefulWidget {
  final Map<String, dynamic> initialDealbreakers;
  final Future<void> Function(Map<String, dynamic> updated) onSave;

  const _DealbreakersSheet({
    required this.initialDealbreakers,
    required this.onSave,
  });

  @override
  State<_DealbreakersSheet> createState() => _DealbreakersSheetState();
}

class _DealbreakersSheetState extends State<_DealbreakersSheet> {
  late final Map<String, Map<String, dynamic>> _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = {};
    for (final f in vynkDealbreakerFields) {
      final raw = widget.initialDealbreakers[f.key];
      if (raw is Map) {
        final mode = (raw['mode']?.toString() ?? 'ignore').toLowerCase();
        final vals = List<String>.from((raw['values'] as List?) ?? const []);
        _draft[f.key] = {
          'mode': mode,
          'values': vals,
        };
      } else {
        _draft[f.key] = {
          'mode': 'ignore',
          'values': <String>[],
        };
      }
    }
  }

  Future<void> _handleSave() async {
    setState(() => _saving = true);
    final payload = <String, dynamic>{};
    for (final entry in _draft.entries) {
      final mode = entry.value['mode'] as String? ?? 'ignore';
      final vals = List<String>.from((entry.value['values'] as List?) ?? const []);
      if (mode != 'ignore' && vals.isNotEmpty) {
        payload[entry.key] = {'mode': mode, 'values': vals};
      }
    }
    try {
      await widget.onSave(payload);
      if (mounted) Navigator.of(context).pop(payload);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.82,
        maxChildSize: 0.94,
        minChildSize: 0.52,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: VynkColors.textMuted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preferences & Dealbreakers',
                          style: VynkText.screenTitle(context),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Private matching rules. Other people never see your dealbreakers.',
                          style: VynkText.metadata(context),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : _handleSave,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            'Apply',
                            style: GoogleFonts.outfit(
                              color: VynkColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            Divider(color: VynkColors.borderSubtle, height: 1),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                itemCount: vynkDealbreakerFields.length,
                separatorBuilder: (_, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Divider(color: VynkColors.borderSubtle, height: 1),
                ),
                itemBuilder: (_, idx) {
                  final f = vynkDealbreakerFields[idx];
                  final rule = _draft[f.key]!;
                  final mode = rule['mode'] as String? ?? 'ignore';
                  final vals =
                      List<String>.from((rule['values'] as List?) ?? const []);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.label,
                        style: VynkText.sectionHeading(context),
                      ),
                      const SizedBox(height: 8),
                      for (final choice in const [
                        ('ignore', "Doesn't matter"),
                        ('prefer', 'Preference'),
                        ('dealbreaker', 'Dealbreaker'),
                      ])
                        InkWell(
                          borderRadius: BorderRadius.circular(VynkRadii.sm),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              rule['mode'] = choice.$1;
                              if (choice.$1 != 'ignore' && vals.isEmpty) {
                                rule['values'] = [f.options.first.code];
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Icon(
                                  mode == choice.$1
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  size: 20,
                                  color: mode == choice.$1
                                      ? (choice.$1 == 'dealbreaker'
                                          ? VynkColors.primary
                                          : VynkColors.accentLight)
                                      : VynkColors.textMuted,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  choice.$2,
                                  style: VynkText.body(
                                    context,
                                    color: mode == choice.$1
                                        ? VynkColors.textPrimary
                                        : VynkColors.textSecondary,
                                  ).copyWith(
                                    fontWeight: mode == choice.$1
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (mode != 'ignore') ...[
                        const SizedBox(height: 8),
                        Text(
                          mode == 'dealbreaker'
                              ? 'Must match one of:'
                              : 'Boost people who are:',
                          style: VynkText.metadata(context),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: f.options.map((opt) {
                            final active = vals.contains(opt.code);
                            return FilterChip(
                              label: Text(opt.label),
                              selected: active,
                              onSelected: (on) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (on && !vals.contains(opt.code)) {
                                    vals.add(opt.code);
                                  } else if (!on && vals.length > 1) {
                                    vals.remove(opt.code);
                                  }
                                  rule['values'] = vals;
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
