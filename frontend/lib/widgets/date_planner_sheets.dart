import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/api_models.dart';
import '../services/api_service.dart';
import '../services/device_security_service.dart';
import '../services/notification_service.dart';
import '../theme.dart';
import 'legal_center_sheet.dart';
import 'vynk_components.dart';

String formatDatePlanDateTime(DateTime dt) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = dt.toLocal();
  final h12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final m = local.minute.toString().padLeft(2, '0');
  final ap = local.hour >= 12 ? 'PM' : 'AM';
  return '${local.day} ${months[local.month - 1]} · $h12:$m $ap';
}

Future<void> openDateInMaps(DatePlaceModel place) async {
  final rawUrl = (place.mapsUrl ?? '').trim();
  Uri? uri;
  if (rawUrl.isNotEmpty) {
    uri = Uri.tryParse(rawUrl);
  }
  uri ??= Uri.parse(
    place.latitude != null && place.longitude != null
        ? 'https://www.google.com/maps/search/?api=1&query=${place.latitude},${place.longitude}'
        : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${place.placeName} ${place.formattedAddress}'.trim())}',
  );
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

Future<bool> addDateToDeviceCalendar({
  required String partnerName,
  required DatePlaceModel place,
  required DateTime scheduledAt,
  String note = '',
}) async {
  final first = partnerName.trim().split(' ').first;
  final title = 'Date with ${first.isNotEmpty ? first : partnerName}';
  final location = [place.placeName, place.formattedAddress]
      .where((s) => s.trim().isNotEmpty)
      .join(', ');
  final endTime = scheduledAt.add(const Duration(hours: 2));

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final ok = await DeviceSecurityService.instance.addCalendarEvent(
      title: title,
      description: note.trim(),
      location: location,
      startTime: scheduledAt,
      endTime: endTime,
    );
    if (ok) return true;
  }

  String fmtUtc(DateTime d) {
    final u = d.toUtc();
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${u.year}${p2(u.month)}${p2(u.day)}T${p2(u.hour)}${p2(u.minute)}${p2(u.second)}Z';
  }

  final gCalUri = Uri.parse(
    'https://calendar.google.com/calendar/render?action=TEMPLATE'
    '&text=${Uri.encodeComponent(title)}'
    '&dates=${fmtUtc(scheduledAt)}/${fmtUtc(endTime)}'
    '&location=${Uri.encodeComponent(location)}'
    '${note.trim().isNotEmpty ? '&details=${Uri.encodeComponent(note.trim())}' : ''}',
  );
  try {
    return await launchUrl(gCalUri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Focused flow to plan a date or propose a new time/place.
Future<bool> showPlanDateSheet(
  BuildContext context, {
  required String recipientId,
  required String partnerName,
  String? existingDateId,
  DatePlaceModel? initialPlace,
  DateTime? initialDateTime,
  String initialNote = '',
  Future<void> Function(
    DatePlaceModel place,
    DateTime scheduledAt,
    String note,
  )? onSubmitCustom,
}) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PlanDateSheet(
      recipientId: recipientId,
      partnerName: partnerName,
      isReschedule: existingDateId != null,
      initialPlace: initialPlace,
      initialDateTime: initialDateTime,
      initialNote: initialNote,
      onSubmitCustom: onSubmitCustom,
    ),
  );
  return res == true;
}

class _PlanDateSheet extends StatefulWidget {
  final String recipientId;
  final String partnerName;
  final bool isReschedule;
  final DatePlaceModel? initialPlace;
  final DateTime? initialDateTime;
  final String initialNote;
  final Future<void> Function(
    DatePlaceModel place,
    DateTime scheduledAt,
    String note,
  )? onSubmitCustom;

  const _PlanDateSheet({
    required this.recipientId,
    required this.partnerName,
    required this.isReschedule,
    this.initialPlace,
    this.initialDateTime,
    this.initialNote = '',
    this.onSubmitCustom,
  });

  @override
  State<_PlanDateSheet> createState() => _PlanDateSheetState();
}

class _PlanDateSheetState extends State<_PlanDateSheet> {
  final _api = ApiService();
  late final TextEditingController _placeCtrl;
  late final TextEditingController _noteCtrl;

  DatePlaceModel? _selectedPlace;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  List<DatePlaceModel> _results = [];
  bool _searching = false;
  bool _submitting = false;
  String? _searchError;
  Timer? _debounce;
  double? _lat;
  double? _lon;

  @override
  void initState() {
    super.initState();
    _selectedPlace = widget.initialPlace;
    _placeCtrl = TextEditingController(
      text: widget.initialPlace?.placeName ?? '',
    );
    _noteCtrl = TextEditingController(text: widget.initialNote);
    final base = widget.initialDateTime?.toLocal() ??
        DateTime.now().add(const Duration(days: 1));
    _selectedDate = DateTime(base.year, base.month, base.day);
    _selectedTime = widget.initialDateTime != null
        ? TimeOfDay.fromDateTime(base)
        : const TimeOfDay(hour: 19, minute: 0);
    _loadHintCoords();
  }

  Future<void> _loadHintCoords() async {
    try {
      final me = await _api.myProfile();
      if (mounted) {
        _lat = me.latitude;
        _lon = me.longitude;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _placeCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    final q = raw.trim();
    if (_selectedPlace != null && q != _selectedPlace!.placeName) {
      setState(() => _selectedPlace = null);
    }
    if (q.length < 2) {
      setState(() {
        _results = [];
        _searching = false;
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(q));
  }

  Future<void> _runSearch(String q) async {
    if (!mounted) return;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final list = await _api.searchDatePlaces(q, lat: _lat, lon: _lon);
      if (!mounted) return;
      setState(() {
        _results = list;
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _searchError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _useGpsLocation() async {
    try {
      final loc = await DeviceSecurityService.instance.getCurrentLocation();
      if (loc != null && mounted) {
        _lat = loc.latitude;
        _lon = loc.longitude;
        if (_placeCtrl.text.trim().length >= 2) {
          unawaited(_runSearch(_placeCtrl.text.trim()));
        } else if (loc.city.isNotEmpty) {
          _placeCtrl.text = 'Cafe in ${loc.city}';
          unawaited(_runSearch(_placeCtrl.text));
        }
      }
    } catch (_) {}
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(now) ? now : _selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 120)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _submit() async {
    final typedName = _placeCtrl.text.trim();
    if (typedName.isEmpty) {
      setState(() => _searchError = 'Choose a venue or type a spot first.');
      return;
    }

    final place = _selectedPlace ??
        DatePlaceModel(
          providerPlaceId: 'manual_${typedName.toLowerCase().hashCode}',
          placeName: typedName,
          formattedAddress: '',
          mapsUrl:
              'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(typedName)}',
          provider: 'manual',
        );

    final scheduled = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    setState(() {
      _submitting = true;
      _searchError = null;
    });

    try {
      if (widget.onSubmitCustom != null) {
        await widget.onSubmitCustom!(place, scheduled, _noteCtrl.text.trim());
      } else {
        await _api.createDatePlan(
          recipientId: widget.recipientId,
          place: place,
          scheduledAt: scheduled,
          note: _noteCtrl.text.trim(),
        );
      }
      unawaited(NotificationService.instance.syncUpcomingDatesWithServer(force: true));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _searchError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final datePreview = formatDatePlanDateTime(
      DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 22 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VynkColors.textMuted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.isReschedule
                    ? 'Suggest another time'
                    : 'Plan a date with ${widget.partnerName.split(' ').first}',
                style: VynkText.screenTitle(context),
              ),
              const SizedBox(height: 14),
              Text(
                'WHERE?',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _placeCtrl,
                onChanged: _onSearchChanged,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search cafe, restaurant, gallery...',
                  prefixIcon: const Icon(Icons.place_outlined),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: 'Use nearby location',
                          icon: const Icon(Icons.my_location_rounded, size: 19),
                          onPressed: _useGpsLocation,
                        ),
                ),
              ),
              if (_selectedPlace != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: VynkColors.success,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _selectedPlace!.formattedAddress.isNotEmpty
                            ? '${_selectedPlace!.placeName} · ${_selectedPlace!.formattedAddress}'
                            : _selectedPlace!.placeName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: VynkText.metadata(
                          context,
                          color: VynkColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (_results.isNotEmpty) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 190),
                  child: Container(
                    decoration: BoxDecoration(
                      color: VynkColors.surfaceLight,
                      borderRadius: BorderRadius.circular(VynkRadii.md),
                      border: Border.all(color: VynkColors.borderSubtle),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _results.length,
                      separatorBuilder: (_, _) =>
                          Divider(color: VynkColors.borderSubtle, height: 1),
                      itemBuilder: (_, idx) {
                        final item = _results[idx];
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: VynkColors.accentLight,
                          ),
                          title: Text(
                            item.placeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VynkText.body(
                              context,
                              color: VynkColors.textPrimary,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                          subtitle: item.formattedAddress.isNotEmpty
                              ? Text(
                                  item.formattedAddress,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: VynkText.caption(context),
                                )
                              : null,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedPlace = item;
                              _placeCtrl.text = item.placeName;
                              _results = [];
                            });
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'WHEN?',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(VynkRadii.md),
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: VynkColors.surfaceLight,
                          borderRadius: BorderRadius.circular(VynkRadii.md),
                          border: Border.all(color: VynkColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: VynkColors.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              datePreview.split(' · ').first,
                              style: VynkText.body(
                                context,
                                color: VynkColors.textPrimary,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(VynkRadii.md),
                      onTap: _pickTime,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: VynkColors.surfaceLight,
                          borderRadius: BorderRadius.circular(VynkRadii.md),
                          border: Border.all(color: VynkColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: VynkColors.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              datePreview.split(' · ').last,
                              style: VynkText.body(
                                context,
                                color: VynkColors.textPrimary,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                maxLength: 240,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Optional note',
                  hintText: "Coffee and then we'll figure it out :)",
                  counterText: '',
                ),
              ),
              if (_searchError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _searchError!,
                  style: VynkText.metadata(context, color: VynkColors.nope),
                ),
              ],
              const SizedBox(height: 18),
              VynkButton(
                label: widget.isReschedule ? 'Send new time' : 'Send invite',
                loading: _submitting,
                onPressed: _submitting ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Independent post-accept safety nudge shown to either participant.
Future<void> showDateSafetyOptInPrompt(
  BuildContext context, {
  required String dateId,
  required String otherUserId,
  required String partnerName,
  required DatePlaceModel place,
  required DateTime? scheduledAt,
}) async {
  final wantsShare = await showModalBottomSheet<bool>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.shield_outlined,
                  color: VynkColors.accentLight,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Want someone you trust to know?',
                    style: VynkText.screenTitle(ctx).copyWith(fontSize: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Share your date details with a trusted contact and set a quiet check-in reminder.',
              style: VynkText.body(ctx, color: VynkColors.textSecondary),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: VynkButton(
                    label: 'Not now',
                    variant: VynkButtonVariant.secondary,
                    height: 46,
                    onPressed: () => Navigator.pop(ctx, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: VynkButton(
                    label: 'Share details',
                    height: 46,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (wantsShare == true && context.mounted) {
    await showTrustedContactShareSheet(
      context,
      dateId: dateId,
      otherUserId: otherUserId,
      partnerName: partnerName,
      place: place,
      scheduledAt: scheduledAt,
    );
  }
}

/// Shares ONLY date details (first name, time, venue, maps link) via OS share / SMS / WhatsApp.
Future<void> showTrustedContactShareSheet(
  BuildContext context, {
  String? dateId,
  String? otherUserId,
  required String partnerName,
  required DatePlaceModel place,
  DateTime? scheduledAt,
}) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  final nameCtrl =
      TextEditingController(text: prefs.getString('vynk_trusted_name') ?? '');
  final phoneCtrl =
      TextEditingController(text: prefs.getString('vynk_trusted_phone') ?? '');
  int afterHours = 3;

  final timeStr = scheduledAt != null
      ? formatDatePlanDateTime(scheduledAt)
      : 'upcoming meetup';
  final first = partnerName.trim().split(' ').first;
  final mapsPart = (place.mapsUrl ?? '').trim().isNotEmpty
      ? '\nMap: ${place.mapsUrl}'
      : '';
  final addrPart = place.formattedAddress.trim().isNotEmpty
      ? ' (${place.formattedAddress.trim()})'
      : '';

  String buildMessage() {
    final friend = nameCtrl.text.trim();
    final hi = friend.isNotEmpty ? 'Hey $friend, ' : '';
    return '${hi}sharing my Vynk date plan:\n'
        'Meeting: ${first.isNotEmpty ? first : partnerName}\n'
        'When: $timeStr\n'
        'Where: ${place.placeName}$addrPart$mapsPart\n'
        "I'll text you once I'm home safe.";
  }

  Future<void> persistAndSchedule(String channel) async {
    await prefs.setString('vynk_trusted_name', nameCtrl.text.trim());
    await prefs.setString('vynk_trusted_phone', phoneCtrl.text.trim());
    if (dateId != null && dateId.isNotEmpty) {
      try {
        await ApiService().recordDateSafetyShare(
          dateId: dateId,
          checkinAfterHours: afterHours,
          channel: channel,
        );
      } catch (_) {}
    }
    await NotificationService.instance.scheduleDateSafetyReminder(
      dateId: dateId,
      otherUserId: otherUserId,
      matchName: partnerName,
      plan: '${place.placeName} · $timeStr',
      afterHours: afterHours,
    );
    unawaited(NotificationService.instance.syncUpcomingDatesWithServer(force: true));
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final msgText = buildMessage();
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Share with trusted contact',
                  style: VynkText.screenTitle(ctx),
                ),
                const SizedBox(height: 4),
                Text(
                  'Includes match name, date, time, and venue only.',
                  style: VynkText.metadata(ctx),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: nameCtrl,
                        onChanged: (_) => setSheet(() {}),
                        style: TextStyle(color: VynkColors.textPrimary),
                        decoration:
                            const InputDecoration(labelText: 'Trusted contact'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        onChanged: (_) => setSheet(() {}),
                        style: TextStyle(color: VynkColors.textPrimary),
                        decoration:
                            const InputDecoration(labelText: 'Phone (optional)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VynkColors.surfaceLight,
                    borderRadius: BorderRadius.circular(VynkRadii.md),
                  ),
                  child: Text(
                    msgText,
                    style: VynkText.metadata(ctx, color: VynkColors.textPrimary)
                        .copyWith(height: 1.4),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '"Home safe?" check-in',
                        style: VynkText.body(ctx),
                      ),
                    ),
                    DropdownButton<int>(
                      value: afterHours,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 2, child: Text('2 hours after')),
                        DropdownMenuItem(value: 3, child: Text('3 hours after')),
                        DropdownMenuItem(value: 4, child: Text('4 hours after')),
                        DropdownMenuItem(value: 14, child: Text('Tomorrow AM')),
                      ],
                      onChanged: (v) => setSheet(() => afterHours = v ?? 3),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                VynkButton(
                  label: 'Share via app / Share sheet',
                  icon: Icons.share_outlined,
                  onPressed: () async {
                    await persistAndSchedule('share_sheet');
                    final sharedNative =
                        await DeviceSecurityService.instance.shareText(
                      text: msgText,
                      title: 'Share Date Plan',
                    );
                    if (!sharedNative) {
                      await Clipboard.setData(ClipboardData(text: msgText));
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted && !sharedNative) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Date details copied & check-in reminder scheduled.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await persistAndSchedule('whatsapp');
                          final digits = phoneCtrl.text
                              .replaceAll(RegExp(r'[^0-9]'), '');
                          final uri = Uri.parse(
                            digits.isNotEmpty
                                ? 'https://wa.me/$digits?text=${Uri.encodeComponent(msgText)}'
                                : 'https://wa.me/?text=${Uri.encodeComponent(msgText)}',
                          );
                          try {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          } catch (_) {
                            await Clipboard.setData(
                              ClipboardData(text: msgText),
                            );
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: const Text('WhatsApp'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await persistAndSchedule('sms');
                          final phone = phoneCtrl.text.trim();
                          final uri = Uri.parse(
                            phone.isNotEmpty
                                ? 'sms:$phone?body=${Uri.encodeComponent(msgText)}'
                                : 'sms:?body=${Uri.encodeComponent(msgText)}',
                          );
                          try {
                            await launchUrl(uri);
                          } catch (_) {
                            await Clipboard.setData(
                              ClipboardData(text: msgText),
                            );
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: const Text('SMS'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  nameCtrl.dispose();
  phoneCtrl.dispose();
}

/// Contextual management sheet for accepted date plans (Open Maps, Calendar, Safety Share, Reschedule, Cancel).
Future<void> showAcceptedDateManagementSheet(
  BuildContext context, {
  required String dateId,
  required String otherUserId,
  required String partnerName,
  required DatePlaceModel place,
  required DateTime? scheduledAt,
  String note = '',
  required Future<void> Function({
    required String action,
    DatePlaceModel? place,
    DateTime? scheduledAt,
    String? note,
  }) onRespond,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Date with ${partnerName.split(' ').first}',
              style: VynkText.screenTitle(ctx),
            ),
            const SizedBox(height: 4),
            Text(
              [
                place.placeName,
                if (scheduledAt != null) formatDatePlanDateTime(scheduledAt),
              ].join(' · '),
              style: VynkText.metadata(ctx, color: VynkColors.textPrimary),
            ),
            if (place.formattedAddress.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(place.formattedAddress, style: VynkText.caption(ctx)),
            ],
            if (note.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(note.trim(), style: VynkText.body(ctx)),
            ],
            const SizedBox(height: 16),
            VynkListRow(
              icon: Icons.map_outlined,
              title: 'Open in Maps',
              onTap: () {
                Navigator.pop(ctx);
                openDateInMaps(place);
              },
            ),
            if (scheduledAt != null)
              VynkListRow(
                icon: Icons.event_outlined,
                title: 'Add to Calendar',
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await addDateToDeviceCalendar(
                    partnerName: partnerName,
                    place: place,
                    scheduledAt: scheduledAt,
                    note: note,
                  );
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Could not open Calendar app.'),
                      ),
                    );
                  }
                },
              ),
            VynkListRow(
              icon: Icons.shield_outlined,
              title: 'Share date with trusted contact',
              onTap: () {
                Navigator.pop(ctx);
                showTrustedContactShareSheet(
                  context,
                  dateId: dateId,
                  otherUserId: otherUserId,
                  partnerName: partnerName,
                  place: place,
                  scheduledAt: scheduledAt,
                );
              },
            ),
            VynkListRow(
              icon: Icons.schedule_rounded,
              title: 'Suggest another time',
              onTap: () async {
                Navigator.pop(ctx);
                await showPlanDateSheet(
                  context,
                  recipientId: otherUserId,
                  partnerName: partnerName,
                  existingDateId: dateId,
                  initialPlace: place,
                  initialDateTime: scheduledAt,
                  initialNote: note,
                  onSubmitCustom: (newPlace, newTime, newNote) => onRespond(
                    action: 'propose_reschedule',
                    place: newPlace,
                    scheduledAt: newTime,
                    note: newNote,
                  ),
                );
              },
            ),
            VynkListRow(
              icon: Icons.close_rounded,
              title: 'Cancel date',
              destructive: true,
              onTap: () async {
                Navigator.pop(ctx);
                await onRespond(action: 'cancel');
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Immediate safety support options when user taps "I need help" —
/// never pretends Vynk itself is an emergency monitoring service.
Future<void> showHomeSafeHelpSheet(
  BuildContext context, {
  required Map<String, dynamic> checkIn,
}) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  final trustedName = prefs.getString('vynk_trusted_name') ?? '';
  final trustedPhone = prefs.getString('vynk_trusted_phone') ?? '';

  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.health_and_safety_outlined,
                  color: VynkColors.nope,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Need help right now?',
                    style: VynkText.screenTitle(ctx),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Vynk does not monitor live emergencies directly. Use these quick actions to reach someone or contact emergency services.',
              style: VynkText.body(ctx, color: VynkColors.textSecondary),
            ),
            const SizedBox(height: 14),
            if (trustedPhone.isNotEmpty)
              VynkListRow(
                icon: Icons.call_outlined,
                title: trustedName.isNotEmpty
                    ? 'Call $trustedName'
                    : 'Call trusted contact',
                subtitle: trustedPhone,
                onTap: () {
                  Navigator.pop(ctx);
                  launchUrl(Uri.parse('tel:$trustedPhone'));
                },
              ),
            VynkListRow(
              icon: Icons.my_location_rounded,
              title: 'Share my current location',
              subtitle: 'Sends your GPS pin via device share / messaging',
              onTap: () async {
                Navigator.pop(ctx);
                final loc =
                    await DeviceSecurityService.instance.getCurrentLocation();
                final text = loc != null
                    ? 'Please check on me — my current location: https://www.google.com/maps/search/?api=1&query=${loc.latitude},${loc.longitude}'
                    : 'Please check on me — I requested help from my Vynk date check-in.';
                final ok = await DeviceSecurityService.instance.shareText(
                  text: text,
                  title: 'Share Location',
                );
                if (!ok && trustedPhone.isNotEmpty) {
                  await launchUrl(
                    Uri.parse(
                      'sms:$trustedPhone?body=${Uri.encodeComponent(text)}',
                    ),
                  );
                }
              },
            ),
            VynkListRow(
              icon: Icons.emergency_outlined,
              title: 'Call Emergency Services (112)',
              destructive: true,
              onTap: () {
                Navigator.pop(ctx);
                launchUrl(Uri.parse('tel:112'));
              },
            ),
            VynkListRow(
              icon: Icons.flag_outlined,
              title: 'Open Vynk Safety & Reporting',
              onTap: () {
                Navigator.pop(ctx);
                showLegalCenterSheet(context, initialDocId: 'safety');
              },
            ),
            const SizedBox(height: 10),
            VynkButton(
              label: "I'm safe now",
              variant: VynkButtonVariant.secondary,
              onPressed: () async {
                Navigator.pop(ctx);
                await NotificationService.instance.markHomeSafe(status: 'good');
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Strictly private post-date reflection. Separate from Home Safe check-in.
/// Never shared with the other participant.
Future<void> showPrivatePostDateFeedbackSheet(
  BuildContext context, {
  required String dateId,
  required String partnerName,
}) async {
  final first = partnerName.trim().split(' ').first;
  String? selected;
  bool submitting = false;

  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How did it go with ${first.isNotEmpty ? first : partnerName}?',
                style: VynkText.screenTitle(ctx),
              ),
              const SizedBox(height: 4),
              Text(
                'Private feedback to help Vynk learn your taste. ${first.isNotEmpty ? first : partnerName} will never see this.',
                style: VynkText.metadata(ctx),
              ),
              const SizedBox(height: 14),
              for (final opt in const [
                ('see_again', '❤️', "I'd see them again"),
                ('good', '🙂', 'Good'),
                ('unsure', '🤔', 'Not sure'),
                ('not_for_me', '🙅', 'Not for me'),
              ])
                InkWell(
                  borderRadius: BorderRadius.circular(VynkRadii.md),
                  onTap: submitting
                      ? null
                      : () async {
                          HapticFeedback.selectionClick();
                          setSheet(() {
                            selected = opt.$1;
                            submitting = true;
                          });
                          try {
                            await ApiService().submitPostDateFeedback(
                              dateId: dateId,
                              outcome: opt.$1,
                            );
                          } catch (_) {}
                          await NotificationService.instance
                              .dismissPostDateFeedback(dateId);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected == opt.$1
                          ? VynkColors.surfaceLight
                          : VynkColors.surface,
                      borderRadius: BorderRadius.circular(VynkRadii.md),
                      border: Border.all(
                        color: selected == opt.$1
                            ? VynkColors.primary
                            : VynkColors.borderSubtle,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(opt.$2, style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 12),
                        Text(
                          opt.$3,
                          style: VynkText.body(
                            ctx,
                            color: VynkColors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          try {
                            await ApiService().submitPostDateFeedback(
                              dateId: dateId,
                              outcome: 'skipped',
                            );
                          } catch (_) {}
                          await NotificationService.instance
                              .dismissPostDateFeedback(dateId);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                  child: Text('Skip', style: VynkText.metadata(ctx)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
