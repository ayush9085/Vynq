import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Generates and plays lightweight PCM WAV audio in RAM for:
/// - Outgoing call ringback tone (looped)
/// - Incoming call ringtone chime (looped)
/// - Distinct notification chimes for Match, Message, and Like events
class CallAudioService {
  CallAudioService._();
  static final CallAudioService instance = CallAudioService._();

  final AudioPlayer _callPlayer = AudioPlayer();
  final AudioPlayer _chimePlayer = AudioPlayer();
  bool _callPlaying = false;
  Uint8List? _ringbackWav;
  Uint8List? _ringtoneWav;
  Uint8List? _matchChimeWav;
  Uint8List? _messageChimeWav;
  Uint8List? _likeChimeWav;

  Future<void> startOutgoingRingback() async {
    await stop();
    try {
      _ringbackWav ??= _buildRingbackWav();
      _callPlaying = true;
      await _callPlayer.setReleaseMode(ReleaseMode.loop);
      await _callPlayer.setVolume(0.42);
      await _callPlayer.play(BytesSource(_ringbackWav!));
    } catch (_) {
      _callPlaying = false;
    }
  }

  Future<void> startIncomingRingtone() async {
    await stop();
    try {
      _ringtoneWav ??= _buildIncomingRingtoneWav();
      _callPlaying = true;
      await _callPlayer.setReleaseMode(ReleaseMode.loop);
      await _callPlayer.setVolume(0.75);
      await _callPlayer.play(BytesSource(_ringtoneWav!));
    } catch (_) {
      _callPlaying = false;
    }
  }

  Future<void> stop() async {
    if (!_callPlaying) return;
    _callPlaying = false;
    try {
      await _callPlayer.stop();
    } catch (_) {}
  }

  /// Play a subtle notification sound tailored to 'match', 'like'/'super_like', or 'message'.
  Future<void> playNotificationChime(String eventType) async {
    if (_callPlaying) return; // Never talk over active ringing call
    try {
      final Uint8List bytes;
      if (eventType == 'match') {
        bytes = _matchChimeWav ??= _buildMatchChimeWav();
      } else if (eventType == 'like' || eventType == 'super_like') {
        bytes = _likeChimeWav ??= _buildLikeChimeWav();
      } else {
        bytes = _messageChimeWav ??= _buildMessageChimeWav();
      }
      await _chimePlayer.setReleaseMode(ReleaseMode.release);
      await _chimePlayer.setVolume(0.55);
      await _chimePlayer.play(BytesSource(bytes));
    } catch (_) {}
  }

  Uint8List _buildRingbackWav() {
    const sampleRate = 16000;
    const totalMs = 2800;
    const activeMs = 1000;
    final totalSamples = (sampleRate * totalMs) ~/ 1000;
    final activeSamples = (sampleRate * activeMs) ~/ 1000;
    final pcm = Int16List(totalSamples);

    for (var i = 0; i < activeSamples; i++) {
      final t = i / sampleRate;
      final fadeIn = (i / 800.0).clamp(0.0, 1.0);
      final fadeOut = ((activeSamples - i) / 900.0).clamp(0.0, 1.0);
      final env = math.min(fadeIn, fadeOut);
      final tone = 0.5 * math.sin(2 * math.pi * 440.0 * t) +
          0.5 * math.sin(2 * math.pi * 480.0 * t);
      pcm[i] = (tone * env * 9500).round();
    }
    return _encodePcm16Wav(pcm, sampleRate);
  }

  Uint8List _buildIncomingRingtoneWav() {
    const sampleRate = 16000;
    const totalMs = 2200;
    final pcm = Int16List((sampleRate * totalMs) ~/ 1000);
    _addPluckedNote(pcm, sampleRate, 40, 320, 587.33, 13000);
    _addPluckedNote(pcm, sampleRate, 250, 420, 783.99, 13000);
    _addPluckedNote(pcm, sampleRate, 820, 320, 587.33, 13000);
    _addPluckedNote(pcm, sampleRate, 1030, 520, 880.00, 13000);
    return _encodePcm16Wav(pcm, sampleRate);
  }

  /// Warm ascending triad chime for Matches (C5 -> E5 -> G5 -> C6).
  Uint8List _buildMatchChimeWav() {
    const sampleRate = 16000;
    final pcm = Int16List((sampleRate * 760) ~/ 1000);
    _addPluckedNote(pcm, sampleRate, 10, 220, 523.25, 11500);
    _addPluckedNote(pcm, sampleRate, 110, 240, 659.25, 11500);
    _addPluckedNote(pcm, sampleRate, 210, 280, 783.99, 11500);
    _addPluckedNote(pcm, sampleRate, 320, 410, 1046.50, 12000);
    return _encodePcm16Wav(pcm, sampleRate);
  }

  /// Soft double-pop chime for Messages (G5 -> B5).
  Uint8List _buildMessageChimeWav() {
    const sampleRate = 16000;
    final pcm = Int16List((sampleRate * 320) ~/ 1000);
    _addPluckedNote(pcm, sampleRate, 10, 120, 783.99, 9800);
    _addPluckedNote(pcm, sampleRate, 110, 190, 987.77, 10400);
    return _encodePcm16Wav(pcm, sampleRate);
  }

  /// Gentle sparkle bell chime for Likes (F5 -> A5).
  Uint8List _buildLikeChimeWav() {
    const sampleRate = 16000;
    final pcm = Int16List((sampleRate * 420) ~/ 1000);
    _addPluckedNote(pcm, sampleRate, 10, 180, 698.46, 10200);
    _addPluckedNote(pcm, sampleRate, 140, 250, 880.00, 11000);
    return _encodePcm16Wav(pcm, sampleRate);
  }

  void _addPluckedNote(
    Int16List pcm,
    int sampleRate,
    int startMs,
    int durMs,
    double freq,
    double amp,
  ) {
    final startIdx = (sampleRate * startMs) ~/ 1000;
    final count = (sampleRate * durMs) ~/ 1000;
    for (var j = 0; j < count && (startIdx + j) < pcm.length; j++) {
      final t = j / sampleRate;
      final fadeIn = (j / 240.0).clamp(0.0, 1.0);
      final fadeOut = math.exp(-3.6 * (j / count));
      final env = fadeIn * fadeOut;
      final sig = 0.75 * math.sin(2 * math.pi * freq * t) +
          0.2 * math.sin(2 * math.pi * (freq * 2) * t);
      final mixed = pcm[startIdx + j] + (sig * env * amp).round();
      pcm[startIdx + j] = mixed.clamp(-32767, 32767);
    }
  }

  Uint8List _encodePcm16Wav(Int16List samples, int sampleRate) {
    final dataSize = samples.length * 2;
    final byteData = ByteData(44 + dataSize);
    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      byteData.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return byteData.buffer.asUint8List();
  }
}
