import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

Future<Uint8List?> capturePhotoFromWebCamera(BuildContext context) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _WebCameraDialog(),
  );
}

class _WebCameraDialog extends StatefulWidget {
  const _WebCameraDialog();

  @override
  State<_WebCameraDialog> createState() => _WebCameraDialogState();
}

class _WebCameraDialogState extends State<_WebCameraDialog> {
  static int _viewCounter = 0;

  late final String _viewType;
  late final web.HTMLVideoElement _video;
  web.MediaStream? _stream;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _viewType = 'nsv-web-camera-${_viewCounter++}';
    _video = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..playsInline = true
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.borderRadius = '12px'
      ..style.backgroundColor = '#111111';

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int _) => _video,
    );
    _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      final devices = web.window.navigator.mediaDevices;
      web.MediaStream stream;
      try {
        final constraints = web.MediaStreamConstraints(
          video: {'facingMode': 'environment'}.jsify()!,
          audio: false.toJS,
        );
        stream = await devices.getUserMedia(constraints).toDart;
      } catch (_) {
        final fallback = web.MediaStreamConstraints(
          video: true.toJS,
          audio: false.toJS,
        );
        stream = await devices.getUserMedia(fallback).toDart;
      }
      if (!mounted) {
        _stopStream(stream);
        return;
      }
      _stream = stream;
      _video.srcObject = stream;
      try {
        await _video.play().toDart;
      } catch (_) {}
      if (mounted) {
        setState(() => _ready = true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Không thể mở camera trình duyệt. Hãy cấp quyền truy cập camera hoặc chọn ảnh từ máy.';
        });
      }
    }
  }

  void _stopStream(web.MediaStream? stream) {
    if (stream == null) return;
    final tracks = stream.getTracks().toDart;
    for (final track in tracks) {
      track.stop();
    }
  }

  @override
  void dispose() {
    _stopStream(_stream);
    _video.srcObject = null;
    super.dispose();
  }

  void _capture() {
    final w = _video.videoWidth;
    final h = _video.videoHeight;
    if (w <= 0 || h <= 0) return;

    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) return;
    ctx.drawImage(_video, 0, 0);

    final dataUrl = canvas.toDataURL('image/png');
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return;
    final bytes = base64Decode(dataUrl.substring(comma + 1));
    _stopStream(_stream);
    _stream = null;
    Navigator.of(context).pop(bytes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.photo_camera_outlined, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chụp ảnh quét chữ (OCR)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AspectRatio(
                aspectRatio: 4 / 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    color: const Color(0xFF141414),
                    child: _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              HtmlElementView(viewType: _viewType),
                              if (!_ready)
                                const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Hủy'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _ready && _error == null ? _capture : null,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Chụp ảnh & Dịch'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
