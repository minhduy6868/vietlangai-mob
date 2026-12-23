import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class LiveMicCapture {
  LiveMicCapture() : _recorder = AudioRecorder();

  final AudioRecorder _recorder;

  Future<bool> requestPermission() => _recorder.hasPermission();

  double peak = 0;
  int levelSamples = 0;

  Stream<double> watchLevel() {
    return _recorder.onAmplitudeChanged(const Duration(milliseconds: 120)).map((amp) {
      final db = amp.current;
      final level = (!db.isFinite || db <= -55) ? 0.0 : ((db + 50) / 50).clamp(0.0, 1.0);
      levelSamples += 1;
      if (level > peak) peak = level;
      return level;
    });
  }

  Future<void> start() async {
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/nsv-speech-${DateTime.now().millisecondsSinceEpoch}.m4a';
    // Realme/ColorOS often records silence with the advanced codec path,
    // 16 kHz AAC, or a Bluetooth SCO route. Use the built-in mic directly.
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
        numChannels: 1,
        autoGain: true,
        androidConfig: AndroidRecordConfig(
          useLegacy: true,
          manageBluetooth: false,
          audioSource: AndroidAudioSource.mic,
        ),
      ),
      path: path,
    );
  }

  Future<Uint8List?> stop() async {
    final path = await _recorder.stop();
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    try {
      await file.delete();
    } catch (_) {}
    if (bytes.isEmpty) return null;
    return bytes;
  }

  Future<void> cancel() async {
    try {
      await _recorder.cancel();
    } catch (_) {}
  }

  Future<void> dispose() => _recorder.dispose();
}
