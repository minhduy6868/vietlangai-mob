import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ngon_sac_viet/l10n/app_localizations.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../data/local_store.dart';
import '../../../../data/wiring.dart';
import '../../../../domain/language_order.dart';
import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/app_feedback.dart';
import '../../../core/mic_capture.dart';
import '../../../core/native_speech_input.dart';
import '../../../core/speech_play_button.dart';
import '../../../core/web_camera_capture.dart';
import '../../../core/web_speech_input.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../view_models/translate_view_model.dart';

class TranslateView extends ConsumerStatefulWidget {
  const TranslateView({super.key});

  @override
  ConsumerState<TranslateView> createState() => _TranslateViewState();
}

class _TranslateViewState extends ConsumerState<TranslateView> {
  final _textController = TextEditingController();
  String? _sourceCode;
  String? _targetCode;
  int _selectedInputTab = 0; // 0: Bàn phím, 1: Âm thanh (ASR), 2: Quét ảnh (OCR)
  List<TranslationHistoryItem> _recentTranslations = [];

  @override
  void initState() {
    super.initState();
    _textController.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadHistory());
  }

  Future<void> _loadHistory() async {
    final rows = await ref.read(localStoreProvider).history(limit: 12);
    if (mounted) setState(() => _recentTranslations = rows);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  String _extractPrimaryTranslation(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('Chưa có câu ') ||
        trimmed.startsWith('Chưa tìm thấy câu ')) {
      return '';
    }
    final lines = trimmed
        .split('\n')
        .map((line) => line.trim())
        .where(
          (line) =>
              line.isNotEmpty &&
              !line.startsWith('(Đối chiếu:') &&
              !line.startsWith('(Việt:'),
        )
        .toList();
    if (lines.isEmpty) return '';
    return lines.first.replaceFirst(RegExp(r'^•\s*'), '').trim();
  }

  void _swapLanguages() {
    final res = ref.read(translateViewModelProvider).result;
    final currentResult = res?.text ?? '';
    final carryText = _extractPrimaryTranslation(currentResult);
    setState(() {
      final resolvedSource = _sourceCode == 'auto'
          ? (res?.detectedLang?.isNotEmpty == true && res!.detectedLang != 'auto'
                ? res.detectedLang!
                : (res?.sourceLang.isNotEmpty == true && res!.sourceLang != 'auto'
                      ? res.sourceLang
                      : (_targetCode == 'vi' ? 'bdq' : 'vi')))
          : _sourceCode;
      _sourceCode = _targetCode;
      _targetCode = resolvedSource;
      if (carryText.isNotEmpty) {
        _textController.text = carryText;
      }
    });
    if (carryText.isNotEmpty && _sourceCode != null && _targetCode != null) {
      _runTranslate(carryText);
    }
  }

  Future<void> _runTranslate([String? overrideText]) async {
    final input = overrideText ?? _textController.text;
    if (input.trim().isEmpty || _sourceCode == null || _targetCode == null) {
      return;
    }
    if (overrideText != null) {
      _textController.text = overrideText;
    }
    await ref
        .read(translateViewModelProvider.notifier)
        .translate(input, _sourceCode!, _targetCode!);
    await _loadHistory();
  }

  String _capabilityTag(String code) {
    return switch (code) {
      'tyz' || 'rad' || 'bdq' || 'mtq' || 'jra' || 'cjm' || 'khm' || 'zho' || 'lao' || 'tha' || 'yue' || 'shn' || 'en' => 'AI',
      'hmn' => 'Học liệu',
      _ => '',
    };
  }

  List<(String, String)> _samplePhrases(String source, String target) {
    final activeEthnic = source != 'vi' && source != 'en'
        ? source
        : (target != 'vi' && target != 'en' ? target : 'tyz');

    if (source == 'vi') {
      return switch (activeEthnic) {
        'khm' => const [
          ('Chào hỏi', 'Xin chào bà con buổi sáng tốt lành.'),
          ('Hỏi đường', 'Xin hỏi đường đến chợ ở đâu?'),
          ('Cảm ơn', 'Cảm ơn nhiều lắm.'),
        ],
        'zho' => const [
          ('Chào hỏi', 'Xin chào, rất vui được gặp bạn.'),
          ('Hỏi thăm', 'Gần đây có bệnh viện hoặc trạm y tế không?'),
          ('Cảm ơn', 'Cảm ơn sự giúp đỡ của bạn.'),
        ],
        'lao' => const [
          ('Chào hỏi', 'Chào buổi sáng mọi người.'),
          ('Sức khỏe', 'Hôm nay bạn có khỏe không?'),
          ('Cảm ơn', 'Cảm ơn nhiều lắm.'),
        ],
        'tha' => const [
          ('Chào hỏi', 'Xin chào, hôm nay trời thật đẹp.'),
          ('Hỏi thăm', 'Chúc bạn một ngày tốt lành và vui vẻ.'),
          ('Cảm ơn', 'Cảm ơn bạn rất nhiều.'),
        ],
        'yue' => const [
          ('Chào hỏi', 'Xin chào, rất vui được làm quen với bạn.'),
          ('Ẩm thực', 'Chợ Bến Thành có nhiều món ăn rất ngon.'),
          ('Cảm ơn', 'Cảm ơn sự giúp đỡ nhiệt tình của bạn.'),
        ],
        'shn' => const [
          ('Chào hỏi', 'Xin chào bà con bản mường.'),
          ('Cảm ơn', 'Cảm ơn nhiều lắm.'),
        ],
        'bdq' || 'mtq' || 'jra' => const [
          ('Mùa màng', 'Hôm nay trời mát mẻ, bà con cùng nhau lên rẫy.'),
          ('Chào hỏi', 'Xin chào'),
          ('Cảm ơn', 'Cám ơn nhiều lắm'),
          ('Buôn làng', 'Mọi người mặc trang phục truyền thống và đánh chiêng.'),
        ],
        'cjm' => const [
          ('Đời sống', 'Lớp học im phăng phắc'),
          ('Địa danh', 'Làng Gia pui'),
          ('Cảm ơn', 'Cảm ơn'),
        ],
        'hmn' => const [
          ('Cơ bản', 'Xin chào'),
          ('Cơ bản', 'Tạm biệt'),
        ],
        _ => const [
          ('Chào hỏi', 'Xin chào'),
          ('Cảm ơn', 'Cám ơn nhiều lắm'),
          ('Sinh hoạt', 'Hôm nay trời mát mẻ, bà con cùng nhau lên rẫy.'),
          ('Lễ hội', 'Mọi người mặc trang phục truyền thống và đánh chiêng.'),
        ],
      };
    }

    return switch (source) {
      'auto' => const [
        ('Tự nhận diện Ê Đê', 'Ama kâo nao pơ sang dlông awan.'),
        ('Tự nhận diện Ba Na', 'Bơ̆n hăm bôl pơlĕi nao mir.'),
        ('Tự nhận diện Tày', 'Ái chin mác rèo năm mạy.'),
        ('Tự nhận diện Khmer', 'សួស្តី បងប្អូនទាំងអស់គ្នា'),
      ],
      'khm' => const [
        ('Lời chào Khmer', 'សួស្តី បងប្អូនទាំងអស់គ្នា'),
        ('Hỏi thăm', 'តើអ្នកសុខសប្បាយជាទេ?'),
      ],
      'zho' => const [
        ('Hỏi đường', '你好，请问最近的医院在哪里？'),
        ('Cảm ơn', '非常感谢你的帮助。'),
      ],
      'lao' => const [
        ('Lời chào Lào', 'ສະບາຍດີ ທຸກຄົນ ຕອນເຊົ້າ'),
        ('Cảm ơn', 'ຂອບໃຈຫຼາຍໆ'),
      ],
      'tha' => const [
        ('Lời chào Thái', 'สวัสดีครับ ยินดีที่ได้รู้จัก'),
        ('Cảm ơn', 'ขอบคุณมากครับ'),
      ],
      'yue' => const [
        ('Lời chào Quảng Đông', '你好，好高興認識你。'),
        ('Cảm ơn', '多謝晒你幫忙！'),
      ],
      'shn' => const [
        ('Lời chào Shan', 'မႂ်ႇသုင်ၶႃႈ'),
        ('Cảm ơn', 'ယိၼ်းၸူမ်းၶႃႈ'),
      ],
      'rad' => const [
        ('Câu Ê Đê', 'Brei drei bi mguô̆p čiăng ƀơ̆ng boh taŏ.'),
        ('Đời sống', 'Hôm nay thời tiết rất đẹp.'),
      ],
      'tyz' => const [
        ('Câu Tày', 'Ái chin mác rèo năm mạy.'),
        ('Hội thoại', 'Xin chào'),
      ],
      'cjm' => const [
        ('Câu Chăm Latin', 'aduk bac gandeng krap'),
        ('Địa danh Chăm', 'tanâh aia puei'),
      ],
      _ => const [
        ('Mẫu tiếng Việt', 'Chúc mọi người buổi sáng vui vẻ.'),
        ('Mẫu tiếng Anh', 'Hello, nice to meet you.'),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final languagesAsync = ref.watch(languagesProvider);
    final translation = ref.watch(translateViewModelProvider);
    final locale = ref.watch(settingsViewModelProvider).locale.languageCode;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 960;

    return languagesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('$error')),
      data: (rows) {
        if (rows.isEmpty) return Center(child: Text(l10n.emptyPeoples));

        final preferredEthnic =
            ref.read(settingsViewModelProvider).defaultEthnicLang;
        _sourceCode ??= preferredEthnic ?? firstEthnic(rows)?.code ?? rows.first.code;
        _targetCode ??= vietnamese(rows)?.code ?? 'vi';

        final isAutoSource = _sourceCode == 'auto';
        final sourceLang = isAutoSource
            ? null
            : rows.firstWhere(
                (r) => r.code == _sourceCode,
                orElse: () => rows.first,
              );
        final targetLang = rows.firstWhere(
          (r) => r.code == _targetCode,
          orElse: () => rows.last,
        );

        final detectedCode = isAutoSource
            ? (translation.result?.detectedLang ??
                  translation.result?.sourceLang)
            : null;
        final detectedLang = (detectedCode != null &&
                detectedCode.isNotEmpty &&
                detectedCode != 'auto' &&
                detectedCode != 'und')
            ? rows.where((r) => r.code == detectedCode).firstOrNull
            : null;
        final sourceDisplayName = isAutoSource
            ? (detectedLang != null
                  ? 'Tự động (${displayName(detectedLang)})'
                  : 'Tự động phát hiện')
            : displayName(sourceLang!);
        final effectiveSourceCode = isAutoSource
            ? (detectedLang?.code ?? 'vi')
            : sourceLang!.code;

        final activeEthnicCode =
            !isAutoSource && sourceLang!.code != 'vi' && sourceLang.code != 'en'
            ? sourceLang.code
            : (targetLang.code != 'vi' && targetLang.code != 'en'
                  ? targetLang.code
                  : 'tyz');
        final viToEthnic = !isAutoSource && sourceLang!.code == 'vi';
        final quickLanguages = rows.where((r) => r.code != 'vi').toList();

        final isCompact = width < 520;
        final matrixBar = Card(
          child: Padding(
            padding: EdgeInsets.all(isCompact ? 11 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isCompact
                            ? 'Ngôn ngữ đối chiếu'
                            : 'Chọn nhanh ngôn ngữ đối chiếu với Tiếng Việt',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontSize: isCompact ? 12.5 : 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      style: isCompact
                          ? FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            )
                          : null,
                      onPressed: _swapLanguages,
                      icon: Icon(
                        Icons.swap_horiz_rounded,
                        size: isCompact ? 15 : 18,
                      ),
                      label: Text(
                        isAutoSource
                            ? 'Tự động → ${displayName(targetLang)}'
                            : (viToEthnic ? 'Việt → Dân tộc' : 'Dân tộc → Việt'),
                        style: TextStyle(
                          fontSize: isCompact ? 11.5 : 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: isCompact ? 8 : 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        avatar: Icon(
                          Icons.auto_awesome,
                          size: 15,
                          color: isAutoSource
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.primary,
                        ),
                        label: Text(
                          'Tự động phát hiện',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isAutoSource
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                        selected: isAutoSource,
                        selectedColor: theme.colorScheme.primaryContainer,
                        backgroundColor: theme.colorScheme.surface,
                        side: BorderSide(
                          color: isAutoSource
                              ? theme.colorScheme.primary.withValues(alpha: 0.45)
                              : theme.dividerColor.withValues(alpha: 0.5),
                        ),
                        checkmarkColor: theme.colorScheme.primary,
                        onSelected: (_) {
                          setState(() {
                            _sourceCode = 'auto';
                            _targetCode ??= 'vi';
                          });
                          if (_textController.text.trim().isNotEmpty) {
                            _runTranslate();
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      for (final lang in quickLanguages) ...[
                        Builder(
                          builder: (context) {
                            final tag = _capabilityTag(lang.code);
                            final label = tag.isEmpty
                                ? displayName(lang)
                                : '${displayName(lang)} · $tag';
                            final selected =
                                !isAutoSource && activeEthnicCode == lang.code;
                            return ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? theme.colorScheme.onPrimaryContainer
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                              selected: selected,
                              selectedColor: theme.colorScheme.primaryContainer,
                              backgroundColor: theme.colorScheme.surface,
                              side: BorderSide(
                                color: selected
                                    ? theme.colorScheme.primary.withValues(alpha: 0.45)
                                    : theme.dividerColor.withValues(alpha: 0.5),
                              ),
                              checkmarkColor: theme.colorScheme.primary,
                              onSelected: (_) {
                                setState(() {
                                  if (viToEthnic) {
                                    _sourceCode = 'vi';
                                    _targetCode = lang.code;
                                  } else {
                                    _sourceCode = lang.code;
                                    _targetCode = 'vi';
                                  }
                                });
                                if (_textController.text.trim().isNotEmpty) {
                                  _runTranslate();
                                }
                              },
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      ActionChip(
                        avatar: Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: theme.colorScheme.onSurface,
                        ),
                        label: Text(
                          'Cặp tuỳ chọn',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        backgroundColor: theme.colorScheme.surface,
                        side: BorderSide(
                          color: theme.dividerColor.withValues(alpha: 0.5),
                        ),
                        onPressed: () => _showLanguageModal(
                          rows,
                          isSource: true,
                          locale: locale,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        final mainWorkspace = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildModeRow(l10n),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: theme.cardTheme.color,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF2E2E32)
                      : const Color(0xFFE6DFD5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 12 : 16,
                      isCompact ? 10 : 14,
                      isCompact ? 12 : 16,
                      isCompact ? 10 : 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildLanguageSelectorPill(
                                context,
                                label: sourceDisplayName,
                                onTap: () => _showLanguageModal(
                                  rows,
                                  isSource: true,
                                  locale: locale,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Đổi chiều',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: BoxConstraints(
                                minWidth: isCompact ? 34 : 40,
                                minHeight: isCompact ? 34 : 40,
                              ),
                              onPressed: _swapLanguages,
                              icon: Icon(
                                Icons.swap_horiz_rounded,
                                size: isCompact ? 19 : 22,
                              ),
                            ),
                            Expanded(
                              child: _buildLanguageSelectorPill(
                                context,
                                label: displayName(targetLang),
                                onTap: () => _showLanguageModal(
                                  rows,
                                  isSource: false,
                                  locale: locale,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: isCompact ? 6 : 8),
                        TextField(
                          controller: _textController,
                          minLines: isCompact ? 3 : 4,
                          maxLines: isCompact ? 6 : 7,
                          style: TextStyle(
                            fontSize: isCompact ? 15 : 16.5,
                            height: 1.42,
                          ),
                          decoration: InputDecoration(
                            hintText: l10n.enterText,
                            hintStyle: TextStyle(fontSize: isCompact ? 14.5 : 16),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        SizedBox(height: isCompact ? 6 : 10),
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Nói vào micro',
                              onPressed: () => _pickAudioForSpeech(l10n),
                              icon: const Icon(Icons.mic_none_rounded, size: 20),
                            ),
                            IconButton(
                              tooltip: 'Quét ảnh (OCR)',
                              onPressed: () => _readPhoto(l10n),
                              icon: const Icon(
                                Icons.document_scanner_outlined,
                                size: 20,
                              ),
                            ),
                            SpeechPlayButton(
                              enabled: _textController.text.trim().isNotEmpty,
                              tooltip:
                                  'Nghe phát âm đầu vào ($sourceDisplayName)',
                              buildUrl: () => ref
                                  .read(apiClientProvider)
                                  .ttsUrl(
                                    text: _textController.text,
                                    lang: effectiveSourceCode,
                                  ),
                            ),
                            if (_textController.text.isNotEmpty)
                              IconButton(
                                tooltip: 'Xóa',
                                onPressed: () =>
                                    setState(() => _textController.clear()),
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                            const Spacer(),
                            FilledButton.icon(
                              onPressed: translation.loading
                                  ? null
                                  : () => _runTranslate(),
                              icon: translation.loading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                translation.loading
                                    ? l10n.loading
                                    : l10n.translate,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (translation.error != null ||
                      translation.result != null) ...[
                    Divider(
                      height: 1,
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.4,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: _buildTargetPane(
                        context,
                        l10n: l10n,
                        targetLang: targetLang,
                        translation: translation,
                        detectedSourceName: detectedLang != null
                            ? displayName(detectedLang)
                            : null,
                        effectiveSourceCode: effectiveSourceCode,
                        embedded: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildSamplesSection(
              context,
              isAutoSource ? 'auto' : sourceLang!.code,
              targetLang.code,
            ),
          ],
        );

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 24 : 16,
            vertical: 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  matrixBar,
                  const SizedBox(height: 14),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 65, child: mainWorkspace),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 35,
                          child: _buildHistorySection(context),
                        ),
                      ],
                    )
                  else ...[
                    mainWorkspace,
                    const SizedBox(height: 18),
                    _buildHistorySection(context),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildModeRow(AppLocalizations l10n) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Row(
      children: [
        _buildModeChip(
          index: 0,
          icon: Icons.keyboard_outlined,
          label: 'Bàn phím',
          onTap: () => setState(() => _selectedInputTab = 0),
        ),
        const SizedBox(width: 8),
        _buildModeChip(
          index: 1,
          icon: Icons.mic_none_rounded,
          label: compact ? 'Giọng nói' : 'Âm thanh (ASR)',
          onTap: () {
            setState(() => _selectedInputTab = 1);
            _pickAudioForSpeech(l10n);
          },
        ),
        const SizedBox(width: 8),
        _buildModeChip(
          index: 2,
          icon: Icons.document_scanner_outlined,
          label: compact ? 'Quét ảnh' : 'Quét ảnh (OCR)',
          onTap: () {
            setState(() => _selectedInputTab = 2);
            _readPhoto(l10n);
          },
        ),
      ],
    );
  }

  Widget _buildTargetPane(
    BuildContext context, {
    required AppLocalizations l10n,
    required Language targetLang,
    required TranslateUiState translation,
    String? detectedSourceName,
    String effectiveSourceCode = 'vi',
    bool embedded = false,
  }) {
    final theme = Theme.of(context);

    if (translation.error != null) {
      return Card(
        child: ListTile(
          leading: Icon(
            Icons.error_outline_rounded,
            color: theme.colorScheme.error,
          ),
          title: Text(
            _friendlyError(l10n, translation.error!),
            style: TextStyle(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => showAppAlert(
            context,
            title: l10n.translate,
            message: _friendlyError(l10n, translation.error!),
            tone: AppFeedbackTone.error,
          ),
        ),
      );
    }

    if (translation.result == null) {
      return const SizedBox.shrink();
    }

    return _buildResultCard(
      context,
      translation: translation,
      targetCode: targetLang.code,
      targetName: displayName(targetLang),
      resultText: translation.result!.text,
      pronunciation: translation.pronunciation,
      culturalNote: translation.culturalNote,
      detectedSourceName: detectedSourceName,
      effectiveSourceCode: effectiveSourceCode,
      embedded: embedded,
    );
  }

  Widget _buildSamplesSection(
    BuildContext context,
    String sourceCode,
    String targetCode,
  ) {
    final theme = Theme.of(context);
    final samples = _samplePhrases(sourceCode, targetCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Câu thử nhanh',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (label, sentence) in samples) ...[
                ActionChip(
                  avatar: Icon(
                    Icons.bolt_rounded,
                    size: 15,
                    color: theme.colorScheme.primary,
                  ),
                  label: Text(
                    '$label: "$sentence"',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _runTranslate(sentence),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHistorySection(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Lịch sử tra cứu',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            if (_recentTranslations.isNotEmpty)
              TextButton(
                onPressed: () async {
                  await ref.read(localStoreProvider).clearHistory();
                  await _loadHistory();
                  _show('Đã xóa lịch sử máy', tone: AppFeedbackTone.success);
                },
                child: const Text('Xóa lịch sử', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (_recentTranslations.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Chưa có lịch sử. Mỗi lần dịch thành công sẽ lưu trên máy để tra lại offline.',
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
          )
        else
          for (final item in _recentTranslations)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _historyCard(context, item, isDark),
            ),
      ],
    );
  }

  Widget _historyCard(
    BuildContext context,
    TranslationHistoryItem item,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isDark ? const Color(0xFF2A2A2E) : const Color(0xFFEFEBE4),
        ),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        title: Text(
          item.source,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          '${item.target} (${item.from} → ${item.to})'
          '${item.engine == null ? '' : ' · ${item.engine}'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpeechPlayButton(
              tooltip: 'Nghe bản dịch (${item.to})',
              buildUrl: () => ref
                  .read(apiClientProvider)
                  .ttsUrl(text: item.target, lang: item.to),
            ),
            Icon(
              Icons.north_west_rounded,
              size: 16,
              color: theme.colorScheme.primary,
            ),
          ],
        ),
        onTap: () async {
          setState(() {
            _textController.text = item.source;
            _sourceCode = item.from;
            _targetCode = item.to;
          });
          await _runTranslate(item.source);
        },
      ),
    );
  }

  Widget _buildLanguageSelectorPill(
    BuildContext context, {
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildModeChip({
    required int index,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isSelected = _selectedInputTab == index;
    final isDark = theme.brightness == Brightness.dark;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.colorScheme.primary.withValues(
                    alpha: isDark ? 0.3 : 0.12,
                  )
                : theme.cardTheme.color,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? theme.colorScheme.primary
                  : (isDark
                        ? const Color(0xFF2E2E32)
                        : const Color(0xFFEBE5DF)),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _friendlyError(AppLocalizations l10n, String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('model_not_ready') ||
        lower.contains('chưa có mô hình') ||
        lower.contains('no reviewed translator')) {
      return l10n.modelNotReady;
    }
    return raw;
  }

  Widget _buildResultCard(
    BuildContext context, {
    required TranslateUiState translation,
    required String targetCode,
    required String targetName,
    required String resultText,
    String? pronunciation,
    String? culturalNote,
    String? detectedSourceName,
    String effectiveSourceCode = 'vi',
    bool embedded = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final warnings = translation.result?.warnings ?? const <String>[];
    final engineName = translation.result?.engine ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF221715) : const Color(0xFFFFF7F6),
        borderRadius: BorderRadius.circular(embedded ? 12 : 16),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(
            alpha: isDark ? 0.4 : 0.25,
          ),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        targetName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    if (detectedSourceName != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Đã nhận diện: $detectedSourceName',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ),
                    if (engineName.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          engineName,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    if (translation.fromGlossary)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondary.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'OFFLINE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                    padding: EdgeInsets.zero,
                    tooltip: 'Phóng to cho người đối diện',
                    icon: const Icon(Icons.fullscreen, size: 19),
                    onPressed: () => _showFullScreenTranslation(
                      resultText: resultText,
                      targetName: targetName,
                      targetCode: targetCode,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                    padding: EdgeInsets.zero,
                    tooltip: 'Sao chép',
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: resultText));
                      _show('Đã sao chép kết quả', tone: AppFeedbackTone.success);
                    },
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                    padding: EdgeInsets.zero,
                    tooltip: 'Chia sẻ',
                    icon: const Icon(Icons.share_outlined, size: 17),
                    onPressed: () => _shareTranslation(resultText),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          SelectableText(
            resultText,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 18.5,
              height: 1.45,
              color: isDark
                  ? const Color(0xFFFFDAD6)
                  : const Color(0xFF410002),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SpeechPlayButton(
                compact: false,
                enabled: resultText.trim().isNotEmpty,
                autoPlay: ref.watch(settingsViewModelProvider).autoPlayTts,
                autoPlayToken: resultText,
                label: 'Nghe phát âm ($targetName)',
                buildUrl: () => ref
                    .read(apiClientProvider)
                    .ttsUrl(text: resultText, lang: targetCode),
              ),
              SpeechPlayButton(
                compact: false,
                enabled: _textController.text.trim().isNotEmpty,
                label: 'Nghe câu gốc',
                buildUrl: () => ref
                    .read(apiClientProvider)
                    .ttsUrl(
                      text: _textController.text,
                      lang: effectiveSourceCode,
                    ),
              ),
            ],
          ),
          if (pronunciation != null && pronunciation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Phiên âm: $pronunciation',
              style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
          if (culturalNote != null && culturalNote.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1B1B1E) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF333338)
                      : const Color(0xFFEBE5DF),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      culturalNote,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              warnings.join('\n'),
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showLanguageModal(
    List<Language> rows, {
    required bool isSource,
    required String locale,
  }) {
    showAppPanel<void>(
      context: context,
      maxWidth: 440,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Text(
                    isSource ? 'Chọn ngôn ngữ nguồn' : 'Chọn ngôn ngữ đích',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: isSource ? rows.length + 1 : rows.length,
                    itemBuilder: (context, index) {
                      if (isSource && index == 0) {
                        final isSelected = _sourceCode == 'auto';
                        return ListTile(
                          leading: Icon(
                            Icons.auto_awesome,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            'Tự động phát hiện (AI LangID)',
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'auto · Tự nhận diện ngôn ngữ đầu vào (CharNgram OOD ≥ 90%)',
                            style: TextStyle(height: 1.35),
                          ),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: Theme.of(context).colorScheme.primary,
                                )
                              : null,
                          onTap: () {
                            setState(() => _sourceCode = 'auto');
                            Navigator.pop(context);
                          },
                        );
                      }
                      final item = rows[isSource ? index - 1 : index];
                      final isSelected = isSource
                          ? item.code == _sourceCode
                          : item.code == _targetCode;
                      return ListTile(
                        title: Text(
                          item.role == 'auxiliary' || item.code == 'en'
                              ? '${displayName(item)} · ${AppLocalizations.of(context).viaVietnamese}'
                              : displayName(item),
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          '${item.code} · ${item.family}\n${item.orthography}',
                          style: const TextStyle(height: 1.35),
                        ),
                        isThreeLine: true,
                        trailing: isSelected
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: () {
                          setState(() {
                            if (isSource) {
                              _sourceCode = item.code;
                            } else {
                              _targetCode = item.code;
                            }
                          });
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showFullScreenTranslation({
    required String resultText,
    required String targetName,
    required String targetCode,
  }) {
    final source = _textController.text.trim();
    showDialog<void>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: Text(targetName),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (source.isNotEmpty) ...[
                      Text(
                        source,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    SelectableText(
                      resultText,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Center(
                      child: SpeechPlayButton(
                        compact: false,
                        enabled: resultText.trim().isNotEmpty,
                        label: 'Nghe phát âm ($targetName)',
                        buildUrl: () => ref
                            .read(apiClientProvider)
                            .ttsUrl(text: resultText, lang: targetCode),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _recordFromMic() async {
    final capture = LiveMicCapture();
    try {
      final allowed = await capture.requestPermission();
      if (!mounted) return;
      if (!allowed) {
        _show(
          'Cần bật quyền Micro để nói.',
          tone: AppFeedbackTone.error,
        );
        final status = await Permission.microphone.status;
        if (status.isPermanentlyDenied) await openAppSettings();
        return;
      }
      await capture.start();
      if (!mounted) {
        await capture.cancel();
        return;
      }
      final keep = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _MicListeningDialog(capture: capture),
      );
      if (keep != true) {
        await capture.cancel();
        return;
      }
      final bytes = await capture.stop();
      if (!mounted) return;
      if (capture.levelSamples > 3 && capture.peak < 0.04) {
        _show(
          'Micro không nhận thấy tiếng. Hãy bật quyền micro cho Ngôn Sắc Việt trong Cài đặt Realme, rồi nói gần mic hơn.',
          tone: AppFeedbackTone.error,
        );
        return;
      }
      if (bytes == null || bytes.isEmpty) {
        _show('Không thu được giọng nói. Thử nói lại.', tone: AppFeedbackTone.error);
        return;
      }
      _show('Đang nhận dạng giọng nói...');
      final res = await ref.read(translateViewModelProvider.notifier).translateSpeech(
            bytes: bytes,
            filename: 'speech.m4a',
            source: _sourceCode ?? 'auto',
            target: _targetCode ?? 'vi',
            contentType: 'audio/mp4',
          );
      if (!mounted) return;
      if (res == null) {
        final err = ref.read(translateViewModelProvider).error;
        _show(err ?? 'Không nhận dạng được âm thanh.', tone: AppFeedbackTone.error);
        return;
      }
      final recognized = (res.recognizedText ?? '').trim();
      if (recognized.isEmpty) {
        final warning = res.warnings.isNotEmpty
            ? res.warnings.join(' ')
            : 'Đã thu âm nhưng không nhận ra lời nói.';
        _show(warning, tone: AppFeedbackTone.error);
        return;
      }
      _textController.text = recognized;
      await _loadHistory();
    } catch (err) {
      await capture.cancel();
      if (!mounted) return;
      _show('Không mở được micro ($err)', tone: AppFeedbackTone.error);
    } finally {
      await capture.dispose();
    }
  }

  Future<void> _pickAudioForSpeech(AppLocalizations l10n) async {
    if (kIsWeb && isWebSpeechSupported) {
      final mode = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'Chọn cách nhập giọng nói',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.mic),
                  title: const Text('Nói trực tiếp bằng Micro'),
                  subtitle: const Text('Nhận diện Tiếng Việt / Tiếng Anh trực tiếp để dịch ngay'),
                  onTap: () => Navigator.pop(context, 'mic'),
                ),
                ListTile(
                  leading: const Icon(Icons.audio_file_outlined),
                  title: const Text('Tải tệp âm thanh (Whisper ASR)'),
                  subtitle: const Text('Chọn file .wav, .mp3, .m4a có sẵn trên máy'),
                  onTap: () => Navigator.pop(context, 'file'),
                ),
              ],
            ),
          );
        },
      );
      if (mode == null || !mounted) return;
      if (mode == 'mic') {
        final lang = _sourceCode == 'en' ? 'en-US' : 'vi-VN';
        final spoken = await captureSpeechFromWebMic(context, lang: lang);
        if (spoken == null || spoken.trim().isEmpty || !mounted) return;
        setState(() {
          if (_sourceCode == null || _sourceCode == 'auto') {
            _sourceCode = lang == 'en-US' ? 'en' : 'vi';
          }
          if (_targetCode == _sourceCode) {
            _targetCode = 'bdq';
          }
        });
        await _runTranslate(spoken.trim());
        return;
      }
    }

    if (!kIsWeb) {
      final spoken = await captureSpeechFromNativeMic(
        context,
        sourceCode: _sourceCode ?? 'vi',
      );
      if (!mounted) return;
      if (spoken == kFallbackWhisperSentinel) {
        await _recordFromMic();
        return;
      }
      if (spoken == null || spoken.trim().isEmpty) return;
      final clean = spoken.trim();
      _textController.text = clean;
      setState(() {
        if (_sourceCode == null || _sourceCode == 'auto') {
          _sourceCode = 'vi';
        }
        if (_targetCode == _sourceCode) {
          _targetCode = 'bdq';
        }
      });
      await _runTranslate(clean);
      return;
    }

    final PlatformFile file;
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['wav', 'mp3', 'm4a', 'ogg', 'webm', 'flac', 'mp4'],
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      file = result.files.single;
    } catch (err) {
      if (!mounted) return;
      _show('Không mở được tệp âm thanh ($err)', tone: AppFeedbackTone.error);
      return;
    }
    if (!mounted) return;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      _show('Không đọc được tệp âm thanh.', tone: AppFeedbackTone.error);
      return;
    }
    _show('Đang nhận dạng giọng nói bằng Whisper ASR...');
    final res = await ref.read(translateViewModelProvider.notifier).translateSpeech(
          bytes: bytes,
          filename: file.name,
          source: _sourceCode ?? 'auto',
          target: _targetCode ?? 'vi',
        );
    if (!mounted) return;
    if (res == null) {
      final err = ref.read(translateViewModelProvider).error;
      _show(err ?? 'Không nhận dạng được âm thanh.', tone: AppFeedbackTone.error);
      return;
    }
    final recognized = (res.recognizedText ?? '').trim();
    if (recognized.isNotEmpty) {
      _textController.text = recognized;
    }
    await _loadHistory();
  }

  Future<void> _shareTranslation(String resultText) async {
    final source = _textController.text.trim();
    final payload = [
      if (source.isNotEmpty) source,
      resultText,
      '${_sourceCode ?? '?'} → ${_targetCode ?? '?'} · Ngôn Sắc Việt',
    ].join('\n');
    try {
      await SharePlus.instance.share(ShareParams(text: payload));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: payload));
      if (mounted) {
        _show('Đã sao chép để chia sẻ', tone: AppFeedbackTone.success);
      }
    }
  }

  Future<void> _readPhoto(AppLocalizations l10n) async {
    if (kIsWeb) {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (context) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    l10n.ocrSourceTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: Text(l10n.ocrCamera),
                  subtitle: const Text('Mở camera trực tiếp trên trình duyệt'),
                  onTap: () => Navigator.pop(context, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: Text(l10n.ocrGallery),
                  subtitle: const Text('Chọn tệp ảnh có sẵn trên máy'),
                  onTap: () => Navigator.pop(context, ImageSource.gallery),
                ),
              ],
            ),
          );
        },
      );
      if (source == null || !mounted) return;

      Uint8List? bytes;
      String filename = 'camera_capture.png';
      if (source == ImageSource.camera) {
        bytes = await capturePhotoFromWebCamera(context);
        if (bytes == null || bytes.isEmpty || !mounted) return;
      } else {
        final picked = await FilePicker.pickFiles(
          type: FileType.image,
          withData: true,
        );
        if (picked == null || picked.files.isEmpty || !mounted) return;
        final file = picked.files.single;
        bytes = file.bytes;
        filename = file.name;
      }
      if (bytes == null || bytes.isEmpty) {
        _show(l10n.ocrEmpty, tone: AppFeedbackTone.error);
        return;
      }
      _show(l10n.ocrScanning);
      final result = await ref
          .read(translateViewModelProvider.notifier)
          .translateImage(
            bytes: bytes,
            filename: filename,
            source: _sourceCode ?? 'auto',
            target: _targetCode ?? 'vi',
          );
      if (!mounted) return;
      if (result == null) {
        final err = ref.read(translateViewModelProvider).error;
        _show(err ?? l10n.ocrUnavailable, tone: AppFeedbackTone.error);
        return;
      }
      final recognized = (result.recognizedText ?? '').trim();
      if (recognized.isNotEmpty) _textController.text = recognized;
      await _loadHistory();
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  l10n.ocrSourceTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(l10n.ocrCamera),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(l10n.ocrGallery),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (source == null || !mounted) return;
    await _scanImage(l10n, source);
  }

  Future<void> _scanImage(AppLocalizations l10n, ImageSource source) async {
    if (!kIsWeb && source == ImageSource.camera) {
      try {
        final perm = await Permission.camera.request();
        if (!mounted) return;
        if (!perm.isGranted) {
          _show(
            perm.isPermanentlyDenied
                ? 'Cần bật quyền Camera trong Cài đặt ứng dụng để chụp ảnh quét chữ.'
                : 'Chưa được cấp quyền Camera để chụp ảnh.',
            tone: AppFeedbackTone.error,
          );
          if (perm.isPermanentlyDenied) {
            await openAppSettings();
          }
          return;
        }
        // Let the permission dialog finish before image_picker starts the camera.
        await Future<void>.delayed(const Duration(milliseconds: 200));
        if (!mounted) return;
      } catch (err) {
        if (!mounted) return;
        _show('Không xin được quyền Camera ($err)', tone: AppFeedbackTone.error);
        return;
      }
    }

    final picker = ImagePicker();
    final XFile? shot;
    try {
      shot = await picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1920,
        maxHeight: 1920,
        preferredCameraDevice: CameraDevice.rear,
      );
    } catch (err) {
      if (!mounted) return;
      _show('Không mở được camera/thư viện ảnh ($err)', tone: AppFeedbackTone.error);
      return;
    }
    if (shot == null || !mounted) return;

    _show(l10n.ocrScanning);
    final sourceLang = _sourceCode ?? 'auto';
    final targetLang = _targetCode ?? 'vi';
    final bytes = await shot.readAsBytes();
    if (bytes.isEmpty) {
      _show(l10n.ocrEmpty, tone: AppFeedbackTone.error);
      return;
    }

    // Use live Server EasyOCR (supports Vietnamese + ethnic Latin diacritics cleanly
    // without relying on stripped ML Kit native .so libraries in the sideload APK).
    final filename = _imageFilename(shot);
    final result = await ref
        .read(translateViewModelProvider.notifier)
        .translateImage(
          bytes: bytes,
          filename: filename,
          source: sourceLang,
          target: targetLang,
        );
    if (!mounted) return;
    if (result == null) {
      final err = ref.read(translateViewModelProvider).error;
      _show(err ?? l10n.ocrUnavailable, tone: AppFeedbackTone.error);
      return;
    }
    final recognized = (result.recognizedText ?? '').trim();
    if (recognized.isEmpty && result.text.trim().isEmpty) {
      _show(l10n.ocrEmpty, tone: AppFeedbackTone.error);
      return;
    }
    if (recognized.isNotEmpty) {
      _textController.text = recognized;
    }
    await _loadHistory();
  }

  String _imageFilename(XFile shot) {
    final name = shot.name.trim();
    if (name.isNotEmpty && name.contains('.')) return name;
    final path = shot.path;
    final slash = path.replaceAll('\\', '/').split('/').last;
    if (slash.contains('.')) return slash;
    final mime = shot.mimeType ?? '';
    if (mime.contains('png')) return 'scan.png';
    if (mime.contains('webp')) return 'scan.webp';
    return 'scan.jpg';
  }

  void _show(String message, {AppFeedbackTone tone = AppFeedbackTone.info}) {
    showAppSnack(context, message, tone: tone);
  }
}

class _MicListeningDialog extends StatefulWidget {
  const _MicListeningDialog({required this.capture});

  final LiveMicCapture capture;

  @override
  State<_MicListeningDialog> createState() => _MicListeningDialogState();
}

class _MicListeningDialogState extends State<_MicListeningDialog> {
  StreamSubscription<double>? _levels;
  double _level = 0;

  @override
  void initState() {
    super.initState();
    _levels = widget.capture.watchLevel().listen((level) {
      if (!mounted) return;
      setState(() => _level = level);
    });
  }

  @override
  void dispose() {
    _levels?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hearing = _level > 0.08;
    return AlertDialog(
      icon: Icon(Icons.mic, size: 36, color: hearing ? Colors.red : null),
      title: Text(hearing ? 'Đang nghe thấy tiếng' : 'Đang nghe'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Nói vào micro phía dưới máy. Thanh càng đầy thì mic càng nghe rõ.'),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _level,
              minHeight: 10,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Dừng và dịch'),
        ),
      ],
    );
  }
}
