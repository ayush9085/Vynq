import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../theme.dart';
import 'vynk_components.dart';

/// Interactive Music Anthem card that resolves a 30-second preview clip
/// and plays it inline via `audioplayers`.
class AnthemPreviewCard extends StatefulWidget {
  final String anthem;
  final bool compact;

  const AnthemPreviewCard({
    super.key,
    required this.anthem,
    this.compact = false,
  });

  @override
  State<AnthemPreviewCard> createState() => _AnthemPreviewCardState();
}

class _AnthemPreviewCardState extends State<AnthemPreviewCard> {
  final _api = ApiService();
  final AudioPlayer _player = AudioPlayer();

  bool _loading = true;
  bool _playing = false;
  String? _trackName;
  String? _artistName;
  String? _artworkUrl;
  String? _previewUrl;
  String? _externalUrl;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
    _resolve();
  }

  @override
  void didUpdateWidget(covariant AnthemPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.anthem != widget.anthem) {
      _player.stop();
      _playing = false;
      _resolve();
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _resolve() async {
    final q = widget.anthem.trim();
    if (q.length < 2) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await _api.getAnthemPreview(q);
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (data['found'] == true) {
          _trackName = data['track_name']?.toString();
          _artistName = data['artist_name']?.toString();
          _artworkUrl = data['artwork_url']?.toString();
          _previewUrl = data['preview_url']?.toString();
          _externalUrl = data['external_url']?.toString();
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _togglePlay() async {
    if (_previewUrl == null || _previewUrl!.isEmpty) {
      if (_externalUrl != null && _externalUrl!.isNotEmpty) {
        await launchUrl(
          Uri.parse(_externalUrl!),
          mode: LaunchMode.externalApplication,
        );
      }
      return;
    }
    if (_playing) {
      await _player.pause();
      if (mounted) setState(() => _playing = false);
    } else {
      await _player.play(UrlSource(_previewUrl!));
      if (mounted) setState(() => _playing = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPreview = _previewUrl != null && _previewUrl!.isNotEmpty;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 2 : 12,
        vertical: widget.compact ? 4 : 10,
      ),
      decoration: widget.compact
          ? null
          : BoxDecoration(
              color: VynkColors.surfaceLight.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
            ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: widget.compact ? 44 : 50,
              height: widget.compact ? 44 : 50,
              child: (_artworkUrl != null && _artworkUrl!.isNotEmpty)
                  ? CachedNetworkImage(
                      imageUrl: _artworkUrl!,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      color: VynkColors.surfaceLight,
                      child: const Icon(
                        Icons.music_note_rounded,
                        color: VynkColors.primary,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Favorite Anthem',
                  style: GoogleFonts.outfit(
                    color: VynkColors.primaryLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _trackName ?? widget.anthem,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                Text(
                  _artistName != null && _artistName!.isNotEmpty
                      ? (_playing ? 'Playing 30s preview · $_artistName' : _artistName!)
                      : (_loading
                          ? 'Finding preview...'
                          : (hasPreview ? 'Tap play for 30s preview' : 'Set on profile')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: _playing ? VynkColors.success : VynkColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (hasPreview || (_externalUrl != null && _externalUrl!.isNotEmpty))
            VynkScaleTap(
              semanticLabel: _playing ? 'Pause anthem' : 'Play anthem preview',
              onTap: _togglePlay,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _playing
                      ? VynkColors.primary
                      : VynkColors.surfaceLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasPreview
                      ? (_playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded)
                      : Icons.open_in_new_rounded,
                  color: _playing ? Colors.white : VynkColors.textPrimary,
                  size: 22,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
