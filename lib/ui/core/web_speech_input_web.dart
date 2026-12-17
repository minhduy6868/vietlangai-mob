import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart';

JSAny? _speechCtor() {
  final win = globalContext;
  final std = win.getProperty('SpeechRecognition'.toJS);
  if (std != null && !std.isUndefinedOrNull) return std;
  final webkit = win.getProperty('webkitSpeechRecognition'.toJS);
  if (webkit != null && !webkit.isUndefinedOrNull) return webkit;
  return null;
}

bool get isWebSpeechSupported => _speechCtor() != null;

Future<String?> captureSpeechFromWebMic(
  BuildContext context, {
  String lang = 'vi-VN',
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _WebSpeechDialog(lang: lang),
  );
}

class _WebSpeechDialog extends StatefulWidget {
  const _WebSpeechDialog({required this.lang});

  final String lang;

  @override
  State<_WebSpeechDialog> createState() => _WebSpeechDialogState();
}

class _WebSpeechDialogState extends State<_WebSpeechDialog> {
  JSObject? _rec;
  String _transcript = '';
  bool _listening = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    final ctor = _speechCtor();
    if (ctor == null) {
      setState(() {
        _error = 'Trình duyệt này chưa hỗ trợ thu âm giọng nói trực tiếp. Hãy dùng Chrome/Edge hoặc tải tệp âm thanh.';
      });
      return;
    }
    try {
      final rec = (ctor as JSFunction).callAsConstructor<JSObject>();
      rec.setProperty('lang'.toJS, widget.lang.toJS);
      rec.setProperty('interimResults'.toJS, true.toJS);
      rec.setProperty('continuous'.toJS, false.toJS);

      rec.setProperty(
        'onresult'.toJS,
        ((JSObject event) {
          final results = event.getProperty('results'.toJS) as JSObject?;
          if (results == null) return;
          final len = (results.getProperty('length'.toJS) as JSNumber?)?.toDartInt ?? 0;
          final buf = StringBuffer();
          for (var i = 0; i < len; i++) {
            final res = results.getProperty(i.toJS) as JSObject?;
            final alt = res?.getProperty(0.toJS) as JSObject?;
            final txt = (alt?.getProperty('transcript'.toJS) as JSString?)?.toDart ?? '';
            if (txt.isNotEmpty) buf.write(txt);
          }
          if (mounted) {
            setState(() => _transcript = buf.toString().trim());
          }
        }).toJS,
      );

      rec.setProperty(
        'onerror'.toJS,
        ((JSObject event) {
          final err = (event.getProperty('error'.toJS) as JSString?)?.toDart ?? '';
          if (mounted) {
            setState(() {
              _listening = false;
              _error = err == 'not-allowed'
                  ? 'Bạn chưa cấp quyền Micro cho trình duyệt.'
                  : 'Không nghe rõ giọng nói ($err). Hãy thử lại.';
            });
          }
        }).toJS,
      );

      rec.setProperty(
        'onend'.toJS,
        ((JSAny? _) {
          if (!mounted) return;
          setState(() => _listening = false);
          if (_transcript.isNotEmpty) {
            Navigator.of(context).pop(_transcript);
          }
        }).toJS,
      );

      _rec = rec;
      setState(() {
        _listening = true;
        _error = null;
      });
      rec.callMethod('start'.toJS);
    } catch (_) {
      setState(() {
        _listening = false;
        _error = 'Không thể khởi động Micro trình duyệt.';
      });
    }
  }

  void _stop() {
    try {
      _rec?.callMethod('stop'.toJS);
    } catch (_) {}
  }

  @override
  void dispose() {
    try {
      _rec?.callMethod('abort'.toJS);
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          Icon(
            _listening ? Icons.mic : Icons.mic_none,
            color: _listening ? theme.colorScheme.primary : null,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Nói trực tiếp để dịch',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _error ??
                  (_listening
                      ? 'Đang nghe (${widget.lang == 'en-US' ? 'Tiếng Anh' : 'Tiếng Việt'})… Hãy nói một câu rõ ràng.'
                      : 'Nhấn Thử lại để nói tiếp.'),
              style: TextStyle(
                fontSize: 13,
                color: _error != null
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurface.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              constraints: const BoxConstraints(minHeight: 72),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                _transcript.isEmpty ? 'Chữ nhận diện sẽ hiện tại đây…' : _transcript,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: _transcript.isEmpty ? FontWeight.w400 : FontWeight.w700,
                  color: _transcript.isEmpty
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.45)
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        if (_error != null)
          FilledButton.tonal(
            onPressed: _start,
            child: const Text('Thử lại'),
          ),
        FilledButton.icon(
          onPressed: _transcript.isNotEmpty
              ? () {
                  _stop();
                  Navigator.of(context).pop(_transcript);
                }
              : (_listening ? _stop : null),
          icon: const Icon(Icons.check, size: 18),
          label: Text(_transcript.isNotEmpty ? 'Dịch ngay' : 'Dừng'),
        ),
      ],
    );
  }
}
