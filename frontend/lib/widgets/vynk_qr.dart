import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../theme.dart';
import 'vynk_components.dart';

/// Pure-Dart spec-compliant QR code generator (Byte mode, ECC Level L, Versions 1..5)
/// plus lightweight finder/grid decoder for Vynk QR cards—zero binary SDK bloat.
class VynkQrCodec {
  static List<int>? _expTable;
  static List<int>? _logTable;

  static void _initGf() {
    if (_expTable != null) return;
    final exp = List<int>.filled(512, 0);
    final log = List<int>.filled(256, 0);
    var x = 1;
    for (var i = 0; i < 255; i++) {
      exp[i] = x;
      log[x] = i;
      x <<= 1;
      if ((x & 0x100) != 0) x ^= 0x11d;
    }
    for (var i = 255; i < 512; i++) {
      exp[i] = exp[i - 255];
    }
    _expTable = exp;
    _logTable = log;
  }

  static int _gfMul(int a, int b) {
    if (a == 0 || b == 0) return 0;
    _initGf();
    return _expTable![_logTable![a] + _logTable![b]];
  }

  static List<int> _rsGeneratorPoly(int degree) {
    var poly = [1];
    for (var i = 0; i < degree; i++) {
      poly = _polyMul(poly, [1, _gfExpVal(i)]);
    }
    return poly;
  }

  static int _gfExpVal(int idx) {
    _initGf();
    return _expTable![idx % 255];
  }

  static List<int> _polyMul(List<int> p, List<int> q) {
    final res = List<int>.filled(p.length + q.length - 1, 0);
    for (var j = 0; j < q.length; j++) {
      for (var i = 0; i < p.length; i++) {
        res[i + j] ^= _gfMul(p[i], q[j]);
      }
    }
    return res;
  }

  static List<int> _rsRemainder(List<int> data, int eccLen) {
    final gen = _rsGeneratorPoly(eccLen);
    final msg = List<int>.filled(data.length + eccLen, 0);
    msg.setRange(0, data.length, data);
    for (var i = 0; i < data.length; i++) {
      final coef = msg[i];
      if (coef != 0) {
        for (var j = 0; j < gen.length; j++) {
          msg[i + j] ^= _gfMul(gen[j], coef);
        }
      }
    }
    return msg.sublist(data.length);
  }

  // (version, totalDataBytes, eccBytesPerBlock, alignmentCenters)
  static const _versionSpecs = <int, ({int dataBytes, int eccBytes, List<int> align})>{
    1: (dataBytes: 19, eccBytes: 7, align: []),
    2: (dataBytes: 34, eccBytes: 10, align: [6, 18]),
    3: (dataBytes: 55, eccBytes: 15, align: [6, 22]),
    4: (dataBytes: 80, eccBytes: 20, align: [6, 26]),
    5: (dataBytes: 108, eccBytes: 26, align: [6, 30]),
  };

  /// Encode a string into a QR boolean grid (true = dark module).
  static List<List<bool>> encode(String text) {
    final raw = utf8.encode(text);
    var version = 1;
    while (version <= 5 && raw.length + 2 > _versionSpecs[version]!.dataBytes) {
      version++;
    }
    if (version > 5) {
      throw ArgumentError('QR payload exceeds supported length (${raw.length} bytes)');
    }
    final spec = _versionSpecs[version]!;
    final size = 17 + 4 * version;

    // Bit buffer: Byte mode (0100) + length (8 bits for v1..v5) + data + terminator + pad
    final bits = <int>[0, 1, 0, 0];
    for (var b = 7; b >= 0; b--) {
      bits.add((raw.length >> b) & 1);
    }
    for (final byteVal in raw) {
      for (var b = 7; b >= 0; b--) {
        bits.add((byteVal >> b) & 1);
      }
    }
    final maxBits = spec.dataBytes * 8;
    for (var i = 0; i < 4 && bits.length < maxBits; i++) {
      bits.add(0);
    }
    while (bits.length % 8 != 0) {
      bits.add(0);
    }
    var padToggle = true;
    while (bits.length < maxBits) {
      final padByte = padToggle ? 0xEC : 0x11;
      padToggle = !padToggle;
      for (var b = 7; b >= 0; b--) {
        bits.add((padByte >> b) & 1);
      }
    }

    final dataBytes = <int>[];
    for (var i = 0; i < bits.length; i += 8) {
      var val = 0;
      for (var b = 0; b < 8; b++) {
        val = (val << 1) | bits[i + b];
      }
      dataBytes.add(val);
    }
    final eccBytes = _rsRemainder(dataBytes, spec.eccBytes);
    final codewords = [...dataBytes, ...eccBytes];

    // Build grid & reserved function mask
    final grid = List.generate(size, (_) => List<bool>.filled(size, false));
    final isFunc = List.generate(size, (_) => List<bool>.filled(size, false));

    void setFunc(int r, int c, bool dark) {
      grid[r][c] = dark;
      isFunc[r][c] = true;
    }

    void drawFinder(int top, int left) {
      for (var dy = -1; dy <= 7; dy++) {
        for (var dx = -1; dx <= 7; dx++) {
          final r = top + dy;
          final c = left + dx;
          if (r < 0 || r >= size || c < 0 || c >= size) continue;
          final dist = dy.abs().compareTo(dx.abs()) > 0
              ? (dy - 3).abs()
              : (dx - 3).abs();
          final maxCheb = (dy - 3).abs() > (dx - 3).abs()
              ? (dy - 3).abs()
              : (dx - 3).abs();
          final dark = dy >= 0 &&
              dy <= 6 &&
              dx >= 0 &&
              dx <= 6 &&
              (maxCheb == 3 || maxCheb <= 1);
          setFunc(r, c, dark);
          assert(dist >= 0);
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    // Timing patterns
    for (var i = 8; i < size - 8; i++) {
      setFunc(6, i, i % 2 == 0);
      setFunc(i, 6, i % 2 == 0);
    }

    // Dark module
    setFunc(size - 8, 8, true);

    // Alignment patterns
    final centers = spec.align;
    for (final cr in centers) {
      for (final cc in centers) {
        if (isFunc[cr][cc]) continue;
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            final dark = dy.abs() == 2 || dx.abs() == 2 || (dy == 0 && dx == 0);
            setFunc(cr + dy, cc + dx, dark);
          }
        }
      }
    }

    // Reserve format info cells
    for (var i = 0; i <= 8; i++) {
      if (i != 6) {
        isFunc[8][i] = true;
        isFunc[i][8] = true;
      }
    }
    for (var i = size - 8; i < size; i++) {
      isFunc[8][i] = true;
      isFunc[i][8] = true;
    }

    // Place codewords in zigzag columns
    final streamBits = <int>[];
    for (final cw in codewords) {
      for (var b = 7; b >= 0; b--) {
        streamBits.add((cw >> b) & 1);
      }
    }

    var bitIdx = 0;
    var up = true;
    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var vert = 0; vert < size; vert++) {
        final r = up ? size - 1 - vert : vert;
        for (var j = 0; j < 2; j++) {
          final c = right - j;
          if (!isFunc[r][c]) {
            final bit = bitIdx < streamBits.length ? streamBits[bitIdx++] : 0;
            grid[r][c] = bit == 1;
          }
        }
      }
      up = !up;
    }

    // Apply Mask 0 ((r + c) % 2 == 0) consistently & stamp Format Info (ECC L = 01, mask 0 = 000 -> 111011111000100)
    // Wait: let's evaluate all 8 masks for best scannability and pick minimum penalty!
    var bestMask = 0;
    var bestPenalty = 1 << 30;
    List<List<bool>>? bestGrid;

    for (var mask = 0; mask < 8; mask++) {
      final candidate = List.generate(size, (r) => List<bool>.from(grid[r]));
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          if (!isFunc[r][c] && _maskBit(mask, r, c)) {
            candidate[r][c] = !candidate[r][c];
          }
        }
      }
      _stampFormatBits(candidate, size, mask);
      final pen = _penaltyScore(candidate, size);
      if (pen < bestPenalty) {
        bestPenalty = pen;
        bestMask = mask;
        bestGrid = candidate;
      }
    }
    assert(bestMask >= 0);
    return bestGrid!;
  }

  static bool _maskBit(int mask, int r, int c) {
    return switch (mask) {
      0 => (r + c) % 2 == 0,
      1 => r % 2 == 0,
      2 => c % 3 == 0,
      3 => (r + c) % 3 == 0,
      4 => ((r ~/ 2) + (c ~/ 3)) % 2 == 0,
      5 => ((r * c) % 2) + ((r * c) % 3) == 0,
      6 => (((r * c) % 2) + ((r * c) % 3)) % 2 == 0,
      7 => (((r + c) % 2) + ((r * c) % 3)) % 2 == 0,
      _ => false,
    };
  }

  static int _formatInfoBits(int eccBits2, int mask) {
    final data = (eccBits2 << 3) | mask;
    var rem = data << 10;
    const gen = 0x537;
    for (var i = 14; i >= 10; i--) {
      if ((rem & (1 << i)) != 0) rem ^= gen << (i - 10);
    }
    return ((data << 10) | rem) ^ 0x5412;
  }

  static void _stampFormatBits(List<List<bool>> grid, int size, int mask) {
    // ECC Level L = 01
    final fmt = _formatInfoBits(1, mask);
    for (var i = 0; i <= 5; i++) {
      grid[8][i] = ((fmt >> i) & 1) == 1;
    }
    grid[8][7] = ((fmt >> 6) & 1) == 1;
    grid[8][8] = ((fmt >> 7) & 1) == 1;
    grid[7][8] = ((fmt >> 8) & 1) == 1;
    for (var i = 9; i < 15; i++) {
      grid[14 - i][8] = ((fmt >> i) & 1) == 1;
    }
    for (var i = 0; i < 8; i++) {
      grid[size - 1 - i][8] = ((fmt >> i) & 1) == 1;
    }
    for (var i = 8; i < 15; i++) {
      grid[8][size - 15 + i] = ((fmt >> i) & 1) == 1;
    }
  }

  static int _penaltyScore(List<List<bool>> m, int size) {
    var score = 0;
    for (var r = 0; r < size; r++) {
      var run = 1;
      for (var c = 1; c < size; c++) {
        if (m[r][c] == m[r][c - 1]) {
          run++;
        } else {
          if (run >= 5) score += 3 + (run - 5);
          run = 1;
        }
      }
      if (run >= 5) score += 3 + (run - 5);
    }
    for (var c = 0; c < size; c++) {
      var run = 1;
      for (var r = 1; r < size; r++) {
        if (m[r][c] == m[r - 1][c]) {
          run++;
        } else {
          if (run >= 5) score += 3 + (run - 5);
          run = 1;
        }
      }
      if (run >= 5) score += 3 + (run - 5);
    }
    return score;
  }

  /// Decode a QR boolean matrix (used both internally & for unit tests + decoded images).
  static String? decodeMatrix(List<List<bool>> grid) {
    final size = grid.length;
    if (size < 21 || (size - 17) % 4 != 0) return null;
    final version = (size - 17) ~/ 4;
    final spec = _versionSpecs[version];
    if (spec == null) return null;

    // Recover mask & ECC from format bits (read 15 bits from top-left copy, XOR 0x5412)
    var fmtRaw = 0;
    for (var i = 0; i <= 5; i++) {
      if (grid[8][i]) fmtRaw |= (1 << i);
    }
    if (grid[8][7]) fmtRaw |= (1 << 6);
    if (grid[8][8]) fmtRaw |= (1 << 7);
    if (grid[7][8]) fmtRaw |= (1 << 8);
    for (var i = 9; i < 15; i++) {
      if (grid[14 - i][8]) fmtRaw |= (1 << i);
    }
    final unmaskedFmt = fmtRaw ^ 0x5412;
    final mask = (unmaskedFmt >> 10) & 0x7;

    // Reconstruct function-cell mask identically to encoder
    final isFunc = List.generate(size, (_) => List<bool>.filled(size, false));
    void markFinder(int top, int left) {
      for (var dy = -1; dy <= 7; dy++) {
        for (var dx = -1; dx <= 7; dx++) {
          final r = top + dy;
          final c = left + dx;
          if (r >= 0 && r < size && c >= 0 && c < size) {
            isFunc[r][c] = true;
          }
        }
      }
    }

    markFinder(0, 0);
    markFinder(0, size - 7);
    markFinder(size - 7, 0);
    for (var i = 8; i < size - 8; i++) {
      isFunc[6][i] = true;
      isFunc[i][6] = true;
    }
    isFunc[size - 8][8] = true;
    for (final cr in spec.align) {
      for (final cc in spec.align) {
        if (isFunc[cr][cc]) continue;
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            isFunc[cr + dy][cc + dx] = true;
          }
        }
      }
    }
    for (var i = 0; i <= 8; i++) {
      if (i != 6) {
        isFunc[8][i] = true;
        isFunc[i][8] = true;
      }
    }
    for (var i = size - 8; i < size; i++) {
      isFunc[8][i] = true;
      isFunc[i][8] = true;
    }

    final bits = <int>[];
    var up = true;
    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var vert = 0; vert < size; vert++) {
        final r = up ? size - 1 - vert : vert;
        for (var j = 0; j < 2; j++) {
          final c = right - j;
          if (!isFunc[r][c]) {
            final rawBit = grid[r][c];
            final unmasked = _maskBit(mask, r, c) ? !rawBit : rawBit;
            bits.add(unmasked ? 1 : 0);
          }
        }
      }
      up = !up;
    }

    if (bits.length < 12) return null;
    final mode = (bits[0] << 3) | (bits[1] << 2) | (bits[2] << 1) | bits[3];
    if (mode != 4) return null; // Byte mode
    var len = 0;
    for (var i = 4; i < 12; i++) {
      len = (len << 1) | bits[i];
    }
    if (len < 0 || 12 + len * 8 > bits.length) return null;
    final out = <int>[];
    for (var i = 0; i < len; i++) {
      var byteVal = 0;
      for (var b = 0; b < 8; b++) {
        byteVal = (byteVal << 1) | bits[12 + i * 8 + b];
      }
      out.add(byteVal);
    }
    try {
      return utf8.decode(out);
    } catch (_) {
      return null;
    }
  }

  /// Decode an RGBA image containing a clean QR code using 1:1:3:1:1 finder centers.
  static String? decodeFromRgba(Uint8List rgba, int width, int height) {
    if (width < 21 || height < 21) return null;
    final lum = Uint8List(width * height);
    var sum = 0;
    for (var i = 0, p = 0; i < lum.length; i++, p += 4) {
      final y = (rgba[p] * 30 + rgba[p + 1] * 59 + rgba[p + 2] * 11) ~/ 100;
      lum[i] = y;
      sum += y;
    }
    final avg = sum ~/ lum.length;
    bool isDark(int x, int y) {
      if (x < 0 || y < 0 || x >= width || y >= height) return false;
      return lum[y * width + x] < avg;
    }

    // Scan horizontal lines for 1:1:3:1:1 finder centers
    final centers = <(double x, double y, double modSize)>[];
    for (var y = 2; y < height - 2; y += 2) {
      final runs = <({int len, bool dark, int startX})>[];
      var curDark = isDark(0, y);
      var runStart = 0;
      for (var x = 1; x < width; x++) {
        final d = isDark(x, y);
        if (d != curDark) {
          runs.add((len: x - runStart, dark: curDark, startX: runStart));
          curDark = d;
          runStart = x;
        }
      }
      runs.add((len: width - runStart, dark: curDark, startX: runStart));
      for (var i = 0; i + 4 < runs.length; i++) {
        if (runs[i].dark &&
            !runs[i + 1].dark &&
            runs[i + 2].dark &&
            !runs[i + 3].dark &&
            runs[i + 4].dark) {
          final total = runs[i].len +
              runs[i + 1].len +
              runs[i + 2].len +
              runs[i + 3].len +
              runs[i + 4].len;
          final mod = total / 7.0;
          if (mod < 1.0) continue;
          bool ok(int len, double target) =>
              (len - target).abs() <= target * 0.55;
          if (ok(runs[i].len, mod) &&
              ok(runs[i + 1].len, mod) &&
              ok(runs[i + 2].len, mod * 3) &&
              ok(runs[i + 3].len, mod) &&
              ok(runs[i + 4].len, mod)) {
            final cx = runs[i + 2].startX + runs[i + 2].len / 2.0;
            // Verify vertical 1:1:3:1:1 around (cx, y)
            final ix = cx.round();
            var top = y;
            while (top > 0 && isDark(ix, top)) {
              top--;
            }
            var bot = y;
            while (bot < height - 1 && isDark(ix, bot)) {
              bot++;
            }
            final centerLen = bot - top - 1;
            if (ok(centerLen, mod * 3)) {
              final cy = (top + 1 + bot - 1) / 2.0;
              var merged = false;
              for (var k = 0; k < centers.length; k++) {
                final existing = centers[k];
                if ((existing.$1 - cx).abs() < mod * 3 &&
                    (existing.$2 - cy).abs() < mod * 3) {
                  centers[k] = (
                    (existing.$1 + cx) / 2,
                    (existing.$2 + cy) / 2,
                    (existing.$3 + mod) / 2,
                  );
                  merged = true;
                  break;
                }
              }
              if (!merged) centers.add((cx, cy, mod));
            }
          }
        }
      }
    }

    if (centers.length < 3) return null;
    // Identify top-left, top-right, bottom-left finder centers via geometry
    centers.sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
    final tl = centers.first;
    final rem = centers.skip(1).toList();
    rem.sort((a, b) => b.$1.compareTo(a.$1));
    final tr = rem.first;
    final bl = rem.last;

    final spanX = tr.$1 - tl.$1;
    final spanY = bl.$2 - tl.$2;
    if (spanX <= 0 || spanY <= 0) return null;
    final avgMod = ((spanX / ((spanX / tl.$3).round())) + tl.$3) / 2;
    final rawSize = (spanX / avgMod).round() + 7;
    // Snap to nearest valid v1..v5 size (21, 25, 29, 33, 37)
    var bestSize = 21;
    var bestDiff = 999;
    for (var s = 21; s <= 37; s += 4) {
      final d = (rawSize - s).abs();
      if (d < bestDiff) {
        bestDiff = d;
        bestSize = s;
      }
    }

    final ux = (tr.$1 - tl.$1) / (bestSize - 7);
    final uy = (tr.$2 - tl.$2) / (bestSize - 7);
    final vx = (bl.$1 - tl.$1) / (bestSize - 7);
    final vy = (bl.$2 - tl.$2) / (bestSize - 7);

    final grid = List.generate(bestSize, (r) {
      return List.generate(bestSize, (c) {
        final dr = r - 3.0;
        final dc = c - 3.0;
        final px = (tl.$1 + dc * ux + dr * vx).round();
        final py = (tl.$2 + dc * uy + dr * vy).round();
        return isDark(px, py);
      });
    });

    return decodeMatrix(grid);
  }
}

class VynkQrWidget extends StatelessWidget {
  final String data;
  final double size;
  final Color foregroundColor;
  final Color backgroundColor;

  const VynkQrWidget({
    super.key,
    required this.data,
    this.size = 180,
    this.foregroundColor = Colors.black,
    this.backgroundColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final matrix = VynkQrCodec.encode(data);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: CustomPaint(
        painter: _QrPainter(matrix: matrix, color: foregroundColor),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  final List<List<bool>> matrix;
  final Color color;

  const _QrPainter({required this.matrix, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final n = matrix.length;
    final cell = size.width / n;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (matrix[r][c]) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell + 0.4, cell + 0.4),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter old) => old.matrix != matrix;
}

/// Captures a PNG of a QR / Share Poster or scans another user's Vynk QR code
/// from camera/gallery or @username link.
Future<void> showVynkQrSheet(
  BuildContext context, {
  required String handle,
  required String displayName,
  required String mbti,
  required void Function(String username) onUsernameResolved,
}) async {
  final picker = ImagePicker();
  final inputCtrl = TextEditingController();
  int tab = 0;
  bool scanning = false;
  String? statusError;

  String? extractHandle(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      final idx = uri.pathSegments.indexOf('u');
      if (idx != -1 && idx + 1 < uri.pathSegments.length) {
        return uri.pathSegments[idx + 1].replaceFirst(RegExp(r'^@+'), '');
      }
      if (uri.scheme == 'vynk' && uri.host == 'u') {
        return uri.pathSegments.first.replaceFirst(RegExp(r'^@+'), '');
      }
    }
    final cleaned = trimmed.replaceFirst(RegExp(r'^@+'), '');
    if (RegExp(r'^[a-zA-Z0-9_.]{3,24}$').hasMatch(cleaned)) return cleaned;
    return null;
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        Future<void> scanPhoto(ImageSource source) async {
          setSheetState(() {
            scanning = true;
            statusError = null;
          });
          try {
            final picked = await picker.pickImage(source: source, maxWidth: 1200);
            if (picked == null) {
              setSheetState(() => scanning = false);
              return;
            }
            final bytes = await picked.readAsBytes();
            final completer = Completer<ui.Image>();
            ui.decodeImageFromList(bytes, completer.complete);
            final img = await completer.future;
            final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
            if (bd == null) throw Exception('Could not decode image');
            final decoded = VynkQrCodec.decodeFromRgba(
              bd.buffer.asUint8List(),
              img.width,
              img.height,
            );
            final target = decoded != null ? extractHandle(decoded) : null;
            if (target == null) {
              setSheetState(() {
                scanning = false;
                statusError =
                    'Could not detect a Vynk QR code in that photo. Try clear lighting or enter @username below.';
              });
              return;
            }
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            onUsernameResolved(target);
          } catch (e) {
            setSheetState(() {
              scanning = false;
              statusError = e.toString().replaceFirst('Exception: ', '');
            });
          }
        }

        final qrUrl = 'https://vynk.app/u/$handle';

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: VynkColors.surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setSheetState(() => tab = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              gradient:
                                  tab == 0 ? VynkColors.heroGradient : null,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                'My QR Code',
                                style: GoogleFonts.outfit(
                                  color: tab == 0
                                      ? Colors.white
                                      : VynkColors.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setSheetState(() => tab = 1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              gradient:
                                  tab == 1 ? VynkColors.heroGradient : null,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                'Scan Code',
                                style: GoogleFonts.outfit(
                                  color: tab == 1
                                      ? Colors.white
                                      : VynkColors.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (tab == 0) ...[
                  VynkQrWidget(data: qrUrl, size: 196),
                  const SizedBox(height: 12),
                  Text(
                    displayName,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  Text(
                    '@$handle · $mbti',
                    style: GoogleFonts.outfit(
                      color: VynkColors.primaryLight,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Friends can scan this QR with Vynk or their phone camera to view your profile.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ] else ...[
                  Text(
                    'Scan a friend\'s Vynk QR or enter their @username',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (statusError != null) ...[
                    Text(
                      statusError!,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: VynkColors.nope,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: VynkButton(
                          label: scanning ? 'Scanning...' : 'Scan with Camera',
                          icon: Icons.qr_code_scanner_rounded,
                          loading: scanning,
                          height: 46,
                          onPressed: scanning
                              ? null
                              : () => scanPhoto(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: VynkButton(
                          label: 'From Photos',
                          icon: Icons.photo_outlined,
                          variant: VynkButtonVariant.secondary,
                          height: 46,
                          onPressed: scanning
                              ? null
                              : () => scanPhoto(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: inputCtrl,
                    style: TextStyle(color: VynkColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Or paste @username / profile link',
                      hintText: '@username or https://vynk.app/u/...',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward_rounded),
                        onPressed: () {
                          final h = extractHandle(inputCtrl.text);
                          if (h != null) {
                            Navigator.pop(ctx);
                            onUsernameResolved(h);
                          } else {
                            setSheetState(() {
                              statusError = 'Enter a valid @username or Vynk URL.';
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
  inputCtrl.dispose();
}
