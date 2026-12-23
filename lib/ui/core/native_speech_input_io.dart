import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

const String kFallbackWhisperSentinel = '__fallback_whisper__';

String _localeForSource(String code) {
  switch (code) {
    case 'en':
      return 'en_US';
    case 'zho':
      return 'zh_CN';
    case 'yue':
      return 'yue_HK';
    case 'tha':
      return 'th_TH';
    case 'khm':
      return 'km_KH';
    case 'lao':
      return 'lo_LA';
    default:
      return 'vi_VN';
  }
}

Future<String?> captureSpeechFromNativeMic(
  BuildContext context, {
  String sourceCode = 'vi',
}) async {
  final perm = await Permission.microphone.request();
  if (!perm.isGranted) {
    if (perm.isPermanentlyDenied) {
      await openAppSettings();
    }
    return null;
  }
  if (!context.mounted) return null;

  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _NativeRealtimeSpeechDialog(
      localeId: _localeForSource(sourceCode),
    ),
  );
}

class _NativeRealtimeSpeechDialog extends StatefulWidget {
  const _NativeRealtimeSpeechDialog({required this.localeId});

  final String localeId;

  @override
  State<_NativeRealtimeSpeechDialog> createState() =>
      _NativeRealtimeSpeechDialogState();
}

class _NativeRealtimeSpeechDialogState
    extends State<_NativeRealtimeSpeechDialog> {
  final SpeechToText _stt = SpeechToText();
  String _transcript = '';
  String _status = 'Đang khởi động micro...';
  double _soundLevel = 0.0;
  bool _listening = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _startListening();
  }

  Future<void> _startListening() async {
    try {
      final available = await _stt.initialize(
        onStatus: (status) {
          if (!mounted || _done) return;
          if (status == 'listening') {
            setState(() {
              _listening = true;
              _status = 'Đang nghe trực tiếp... Hãy nói ngay';
            });
          } else if (status == 'done' || status == 'notListening') {
            setState(() => _listening = false);
            if (_transcript.trim().isNotEmpty && !_done) {
              _finish(_transcript.trim());
            } else if (!_done) {
              setState(() => _status = 'Chưa nghe rõ. Bấm "Nói lại" hoặc chuyển ghi âm Whisper.');
            }
          }
        },
        onError: (err) {
          if (!mounted || _done) return;
          setState(() {
            _listening = false;
            _status = 'Không nhận diện được (${err.errorMsg}). Thử lại hoặc dùng ghi âm Whisper.';
          });
        },
      );

      if (!mounted || _done) return;
      if (!available) {
        _finish(kFallbackWhisperSentinel);
        return;
      }

      await _stt.listen(
        listenOptions: SpeechListenOptions(
          localeId: widget.localeId,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
        onSoundLevelChange: (level) {
          if (!mounted || _done) return;
          final norm = ((level + 2) / 12).clamp(0.0, 1.0);
          setState(() => _soundLevel = norm);
        },
        onResult: (result) {
          if (!mounted || _done) return;
          setState(() {
            _transcript = result.recognizedWords;
          });
          if (result.finalResult && _transcript.trim().isNotEmpty) {
            _finish(_transcript.trim());
          }
        },
      );
    } catch (_) {
      if (!mounted || _done) return;
      _finish(kFallbackWhisperSentinel);
    }
  }

  Future<void> _finish(String? value) async {
    if (_done) return;
    _done = true;
    try {
      await _stt.stop();
    } catch (_) {}
    if (mounted) {
      Navigator.of(context).pop(value);
    }
  }

  @override
  void dispose() {
    _done = true;
    _stt.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ringScale = 1.0 + (_soundLevel * 0.28);

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.mic,
            color: _listening ? theme.colorScheme.primary : theme.colorScheme.outline,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Nói trực tiếp (Realtime)',
              style: TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 64 * ringScale,
            height: 64 * ringScale,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primary.withValues(alpha: 0.14),
            ),
            child: Icon(
              _listening ? Icons.graphic_eq : Icons.mic_none,
              size: 32,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _status,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _transcript.isEmpty
                  ? 'Lời nói của bạn sẽ hiện trực tiếp tại đây...'
                  : _transcript,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: _transcript.isEmpty ? FontWeight.w400 : FontWeight.w600,
                color: _transcript.isEmpty
                    ? theme.colorScheme.onSurfaceVariant
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _finish(kFallbackWhisperSentinel),
            icon: const Icon(Icons.upload_file_outlined, size: 18),
            label: const Text('Hoặc ghi âm gửi Whisper AI'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => _finish(null),
          child: const Text('Hủy'),
        ),
        if (!_listening && _transcript.isEmpty)
          FilledButton.tonal(
            onPressed: _startListening,
            child: const Text('Nói lại'),
          ),
        FilledButton(
          onPressed: _transcript.trim().isEmpty
              ? null
              : () => _finish(_transcript.trim()),
          child: const Text('Dịch ngay'),
        ),
      ],
    );
  }
}
