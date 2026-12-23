import 'dart:typed_data';

class LiveMicCapture {
  double peak = 0;
  int levelSamples = 0;

  Stream<double> watchLevel() => const Stream.empty();

  Future<bool> requestPermission() async => false;

  Future<void> start() async {
    throw UnsupportedError('Ghi âm micro chỉ dùng trên điện thoại.');
  }

  Future<Uint8List?> stop() async => null;

  Future<void> cancel() async {}

  Future<void> dispose() async {}
}
