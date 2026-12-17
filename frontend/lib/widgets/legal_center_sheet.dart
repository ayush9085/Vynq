import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/api_service.dart';
import '../theme.dart';

Future<void> showLegalCenterSheet(
  BuildContext context, {
  String? initialDocId,
  bool showDataExport = false,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _LegalCenterSheet(
      initialDocId: initialDocId,
      showDataExport: showDataExport,
    ),
  );
}

class _LegalCenterSheet extends StatefulWidget {
  final String? initialDocId;
  final bool showDataExport;

  const _LegalCenterSheet({
    this.initialDocId,
    required this.showDataExport,
  });

  @override
  State<_LegalCenterSheet> createState() => _LegalCenterSheetState();
}

class _LegalCenterSheetState extends State<_LegalCenterSheet> {
  final _api = ApiService();
  Map<String, dynamic>? _legal;
  String? _selectedId;
  bool _exporting = false;
  String? _exportedJson;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialDocId;
    _load();
  }

  Future<void> _load() async {
    final data = await _api.getLegalDocuments();
    if (!mounted) return;
    setState(() => _legal = data);
  }

  Future<void> _exportData() async {
    setState(() => _exporting = true);
    try {
      final data = await _api.exportMyData();
      if (!mounted) return;
      final pretty = const JsonEncoder.withIndent('  ').convert(data);
      setState(() {
        _exporting = false;
        _exportedJson = pretty;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs =
        (_legal?['documents'] as List?)?.whereType<Map<String, dynamic>>().toList() ??
            const <Map<String, dynamic>>[];
    final selectedDoc = _selectedId == null
        ? null
        : docs.where((d) => d['id'] == _selectedId).firstOrNull;
    final version = (_legal?['version'] as String?) ?? '2026-01';
    final privacyEmail = (_legal?['privacy_contact'] as String?) ?? 'privacy@vynk.app';
    final safetyEmail = (_legal?['safety_contact'] as String?) ?? 'safety@vynk.app';

    return SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        expand: false,
        builder: (ctx, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    if (selectedDoc != null)
                      IconButton(
                        tooltip: 'All documents',
                        onPressed: () => setState(() => _selectedId = null),
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: VynkColors.textPrimary,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        selectedDoc != null
                            ? (selectedDoc['title'] as String? ?? 'Document')
                            : 'Legal, Privacy & Safety',
                        style: GoogleFonts.outfit(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: VynkColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Icons.close_rounded, color: VynkColors.textMuted),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    if (_legal == null)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (selectedDoc != null) ...[
                      Text(
                        'Policy version $version',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: VynkColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        (selectedDoc['body'] as String?) ?? '',
                        style: GoogleFonts.outfit(
                          color: VynkColors.textPrimary,
                          fontSize: 13.5,
                          height: 1.5,
                        ),
                      ),
                    ] else ...[
                      Text(
                        'Version $version · Privacy ($privacyEmail) · Safety ($safetyEmail)',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: VynkColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...docs.map(
                        (d) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: VynkColors.surfaceLight,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ListTile(
                            title: Text(
                              (d['title'] as String?) ?? '',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w700,
                                color: VynkColors.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              (d['summary'] as String?) ?? '',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: VynkColors.textSecondary,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: VynkColors.textMuted,
                            ),
                            onTap: () => setState(
                              () => _selectedId = d['id'] as String?,
                            ),
                          ),
                        ),
                      ),
                      if (widget.showDataExport) ...[
                        const SizedBox(height: 14),
                        Text(
                          'Your Data Rights (GDPR / DPDP Portability)',
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: VynkColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Download a portable JSON copy of your profile, personality answers, swipes, and messages.',
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            color: VynkColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: _exporting ? null : _exportData,
                          icon: Icon(
                            _exporting
                                ? Icons.hourglass_top_rounded
                                : Icons.download_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _exporting
                                ? 'Preparing export...'
                                : 'Generate My Data Export',
                          ),
                        ),
                        if (_exportedJson != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: VynkColors.background,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: VynkColors.borderSubtle),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Export Ready',
                                      style: GoogleFonts.outfit(
                                        color: VynkColors.success,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const Spacer(),
                                    TextButton.icon(
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: _exportedJson!),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Personal data JSON copied to clipboard.',
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.copy_rounded, size: 15),
                                      label: const Text('Copy JSON'),
                                    ),
                                  ],
                                ),
                                Text(
                                  _exportedJson!.length > 900
                                      ? '${_exportedJson!.substring(0, 900)}\n... (${_exportedJson!.length} chars total)'
                                      : _exportedJson!,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
