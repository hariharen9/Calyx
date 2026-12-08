// Generates assets/audio/alarm.wav: a two-tone beep (880 Hz / 660 Hz),
// 0.25 s each, 0.5 s pause, repeated four times. Pure Dart, no dependencies.
//
//   dart run tool/gen_alarm_tone.dart
//
// The output is 16-bit PCM mono 44.1 kHz, ~4 s long, licensed MIT like the
// rest of Calyx.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int sampleRate = 44100;
const double high = 880;
const double low = 660;
const double beep = 0.25;
const double gap = 0.5;
const int repeats = 4;

List<int> buildWav() {
  final total = repeats * ((beep * 2 + gap) * sampleRate).round();
  final samples = List<int>.filled(total, 0);
  var i = 0;
  for (var r = 0; r < repeats; r++) {
    for (final freq in <double>[high, low]) {
      final n = (beep * sampleRate).round();
      for (var s = 0; s < n; s++) {
        final t = s / sampleRate;
        // Short attack/decay so the beep does not click.
        final env = math.min(1.0, math.min(s / 441.0, (n - s) / 441.0));
        final v = math.sin(2 * math.pi * freq * t) * env * 0.6;
        samples[i++] = (v * 32767).round();
      }
    }
    i += (gap * sampleRate).round();
  }
  final data = Int16List.fromList(samples);
  final dataBytes = data.buffer.asUint8List();

  final header = BytesBuilder();
  void ascii(String s) => header.add(s.codeUnits);

  void u32(int v) {
    final b = ByteData(4)..setUint32(0, v, Endian.little);
    header.add(b.buffer.asUint8List());
  }

  void u16(int v) {
    final b = ByteData(2)..setUint16(0, v, Endian.little);
    header.add(b.buffer.asUint8List());
  }

  ascii('RIFF');
  u32(36 + dataBytes.length);
  ascii('WAVE');
  ascii('fmt ');
  u32(16);
  u16(1); // PCM
  u16(1); // mono
  u32(sampleRate);
  u32(sampleRate * 2); // byte rate
  u16(2); // block align
  u16(16); // bits
  ascii('data');
  u32(dataBytes.length);
  header.add(dataBytes);
  return header.toBytes();
}

void main() {
  final bytes = buildWav();
  final dir = Directory('assets/audio')..createSync(recursive: true);
  final file = File('${dir.path}/alarm.wav')..writeAsBytesSync(bytes);
  stdout.writeln('wrote ${file.path} (${bytes.length} bytes)');
}
