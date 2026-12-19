import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Generates and loops subtle WAV tones for outgoing ringback and incoming calls
/// without adding binary audio asset bloat to the APK.
class CallAudioService {
  CallAudioService._();
  static final CallAudioService instance = CallAudioService._();

  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  Uint8List? _ringbackWav;
  Uint8List? _ringtoneWav;

  Future<void> startOutgoingRingback() async {
    await stop();
    try {
      _ringbackWav ??= _buildRingbackWav();
      _playing = true;
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(0.42);
      await _player.play(BytesSource(_ringbackWav!));
    } catch (_) {
      _playing = false;
    }
  }

  Future<void> startIncomingRingtone() async {
    await stop();
    try {
      _ringtoneWav ??= _buildIncomingRingtoneWav();
      _playing = true;
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(0.75);
      await _player.play(BytesSource(_ringtoneWav!));
    } catch (_) {
      _playing = false;
    }
  }

  Future<void> stop() async {
    if (!_playing) return;
    _playing = false;
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// Warm soft dual-frequency ringback pulse (1.0s on, 1.8s silence).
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

  /// Gentle two-note Vynk incoming chime + cadence (D5 -> G5, repeat).
  Uint8List _buildIncomingRingtoneWav() {
    const sampleRate = 16000;
    const totalMs = 2200;
    final totalSamples = (sampleRate * totalMs) ~/ 1000;
    final pcm = Int16List(totalSamples);

    void addNote(int startMs, int durMs, double freq) {
      final startIdx = (sampleRate * startMs) ~/ 1000;
      final count = (sampleRate * durMs) ~/ 1000;
      for (var j = 0; j < count && (startIdx + j) < totalSamples; j++) {
        final t = j / sampleRate;
        final fadeIn = (j / 320.0).clamp(0.0, 1.0);
        final fadeOut = math.exp(-3.4 * (j / count));
        final env = fadeIn * fadeOut;
        final sig = 0.72 * math.sin(2 * math.pi * freq * t) +
            0.22 * math.sin(2 * math.pi * (freq * 2) * t);
        final mixed = pcm[startIdx + j] + (sig * env * 13000).round();
        pcm[startIdx + j] = mixed.clamp(-32767, 32767);
      }
    }

    addNote(40, 320, 587.33); // D5
    addNote(250, 420, 783.99); // G5
    addNote(820, 320, 587.33); // D5
    addNote(1030, 520, 880.00); // A5
    return _encodePcm16Wav(pcm, sampleRate);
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
    byteData.setUint32(16, 16, Endian.little); // PCM chunk size
    byteData.setUint16(20, 1, Endian.little); // PCM format
    byteData.setUint16(22, 1, Endian.little); // Mono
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
