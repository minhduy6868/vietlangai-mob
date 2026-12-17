import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ngon_sac_viet/l10n/app_localizations.dart';

import '../../../../data/wiring.dart';
import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/app_feedback.dart';
import '../../../core/speech_play_button.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../data/ethnic_encyclopedia.dart';
import '../widgets/heritage_bento_widgets.dart';
import '../widgets/heritage_video_player.dart';

class HeritageDetailView extends ConsumerWidget {
  const HeritageDetailView({required this.slug, super.key});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final locale = ref.watch(settingsViewModelProvider).locale.languageCode;
    final peoples = ref.watch(peoplesProvider);
    final heritage = ref.watch(heritageProvider(slug));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ Di sản & Ngôn ngữ'),
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/heritage');
            }
          },
        ),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/translate'),
            icon: const Icon(Icons.translate_rounded, size: 17),
            label: const Text('Máy dịch'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: peoples.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (rows) {
          People? people;
          for (final row in rows) {
            if (row.slug == slug) {
              people = row;
              break;
            }
          }
          if (people == null) return Center(child: Text(l10n.emptyPeoples));

          final profile = EthnicEncyclopedia.bySlug(slug);
          final items = heritage.asData?.value ?? const [];
          final videoItem = items
              .where((i) => i.kind == 'video' && (i.mediaUrl ?? '').isNotEmpty)
              .firstOrNull;
          final archiveItems = items.where((i) => i.kind != 'video').toList();
          final api = ref.read(apiClientProvider);
          final name = locale == 'vi' ? people.nameVi : people.nameEn;
          final region = locale == 'vi' ? people.regionVi : people.regionEn;
          final accent = profile?.accentColor ?? theme.colorScheme.primary;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1020),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _DetailEnterpriseHero(
                      people: people,
                      profile: profile,
                      name: name,
                      region: region,
                      accent: accent,
                    ),
                    const SizedBox(height: 16),
                    if (videoItem != null) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.play_circle_outline,
                                    color: theme.colorScheme.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      locale == 'vi'
                                          ? videoItem.titleVi
                                          : videoItem.titleEn,
                                      style: GoogleFonts.beVietnamPro(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              HeritageVideoPlayer(
                                url: api.resolveUrl(videoItem.mediaUrl!),
                              ),
                              if (videoItem.bodyVi.trim().isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  locale == 'vi'
                                      ? videoItem.bodyVi
                                      : videoItem.bodyEn,
                                  style: GoogleFonts.beVietnamPro(
                                    fontSize: 13,
                                    height: 1.48,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (profile != null) ...[
                      _TelemetryBentoGrid(profile: profile, people: people),
                      const SizedBox(height: 18),
                      _PhrasebookSection(
                        profile: profile,
                        people: people,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 18),
                      _DeepKnowledgeGrid(profile: profile, isDark: isDark),
                      const SizedBox(height: 18),
                    ],
                    _OriginAndArchiveSection(
                      people: people,
                      items: archiveItems,
                      locale: locale,
                      originLabel: l10n.origin,
                    ),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DetailEnterpriseHero extends StatelessWidget {
  const _DetailEnterpriseHero({
    required this.people,
    required this.profile,
    required this.name,
    required this.region,
    required this.accent,
  });

  final People people;
  final EthnicProfile? profile;
  final String name;
  final String region;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF060813), Color(0xFF10182C), Color(0xFF1E1B2E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.22),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -50,
            right: -40,
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [accent.withValues(alpha: 0.34), Colors.transparent],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (profile != null)
                      EnterpriseStatusPill(
                        label: profile!.aiStatusLabel,
                        color: profile!.aiStatusColor,
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Text(
                        '${people.family} · ISO ${people.languageCode.toUpperCase()}',
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFE2E8F0),
                        ),
                      ),
                    ),
                    if (profile != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${profile!.population} (${profile!.populationRank})',
                          style: GoogleFonts.beVietnamPro(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFE082),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: GoogleFonts.literata(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.location_on_outlined,
                                  size: 15,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  region,
                                  style: GoogleFonts.beVietnamPro(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: const Color(0xFFCBD5E1),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (profile != null && MediaQuery.sizeOf(context).width >= 600)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          profile!.scriptGlyphs,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2,
                            color: accent,
                          ),
                        ),
                      ),
                  ],
                ),
                if (profile != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tag in profile!.highlights)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            tag,
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0F172A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      onPressed: () => context.go('/translate'),
                      icon: const Icon(Icons.translate_rounded, size: 17),
                      label: const Text(
                        'Mở Máy dịch ngay',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      onPressed: () => context.go('/contribute'),
                      icon: const Icon(Icons.add_comment_outlined, size: 17),
                      label: const Text('Góp câu bản ngữ'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TelemetryBentoGrid extends StatelessWidget {
  const _TelemetryBentoGrid({required this.profile, required this.people});

  final EthnicProfile profile;
  final People people;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 760
            ? 4
            : (constraints.maxWidth >= 460 ? 2 : 1);
        final cardWidth =
            (constraints.maxWidth - (cols - 1) * 10) / cols;

        final tiles = [
          (
            'Ngữ hệ & Nhánh',
            profile.familyGroup,
            people.family,
            Icons.account_tree_outlined,
            const Color(0xFF6366F1),
          ),
          (
            'Hệ chữ viết',
            profile.scriptGlyphs,
            profile.scriptName,
            Icons.font_download_outlined,
            const Color(0xFFA855F7),
          ),
          (
            'Ngữ liệu & AI',
            profile.aiStatusLabel,
            profile.corpusStats,
            Icons.hub_outlined,
            const Color(0xFF10B981),
          ),
          (
            'Module tích hợp',
            profile.supportsMt ? 'Dịch 2 chiều sẵn sàng' : 'Đang mở rộng corpus',
            profile.specialModule,
            Icons.memory_rounded,
            const Color(0xFF06B6D4),
          ),
        ];

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final t in tiles)
              Container(
                width: cardWidth,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0E1320) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.09)
                        : const Color(0xFFE6DFD6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(t.$4, size: 16, color: t.$5),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            t.$1,
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      t.$3,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 11.5,
                        height: 1.35,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PhrasebookSection extends StatelessWidget {
  const _PhrasebookSection({
    required this.profile,
    required this.people,
    required this.isDark,
  });

  final EthnicProfile profile;
  final People people;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final accent = profile.accentColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.record_voice_over_rounded, size: 19, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Sổ tay câu mẫu bản ngữ & Nghe phát âm',
                style: GoogleFonts.beVietnamPro(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Trích xuất từ ngữ liệu đã kiểm chứng. Bấm loa để nghe phát âm qua API TTS hoặc sao chép dùng trong Máy dịch.',
          style: GoogleFonts.beVietnamPro(
            fontSize: 12.2,
            color:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(height: 10),
        for (final phrase in profile.phrases) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E1320) : Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.09)
                    : const Color(0xFFE6DFD6),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        phrase.nativeText,
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        phrase.viMeaning,
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        phrase.sourceTag,
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 11,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  children: [
                    if (phrase.speakable)
                      SpeechPlayButton(
                        tooltip: 'Nghe phát âm',
                        buildUrl: () =>
                            '$apiBaseUrl/v1/translate/tts?lang=${Uri.encodeQueryComponent(people.languageCode)}&text=${Uri.encodeQueryComponent(phrase.nativeText)}',
                      ),
                    IconButton(
                      tooltip: 'Sao chép câu mẫu',
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: phrase.nativeText),
                        );
                        if (context.mounted) {
                          showAppSnack(
                            context,
                            'Đã sao chép: "${phrase.nativeText}"',
                            tone: AppFeedbackTone.success,
                          );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _DeepKnowledgeGrid extends StatelessWidget {
  const _DeepKnowledgeGrid({required this.profile, required this.isDark});

  final EthnicProfile profile;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final pillars = [
      (
        'Kiến trúc & Không gian sống',
        profile.architectureNote,
        Icons.villa_outlined,
        const Color(0xFFD5A34A),
      ),
      (
        'Di sản Phi vật thể, Nghệ thuật & Lễ hội',
        profile.festivalAndArtNote,
        Icons.celebration_outlined,
        const Color(0xFFEC4899),
      ),
      (
        'Ngôn ngữ học & Đặc trưng Chữ viết',
        profile.linguisticsNote,
        Icons.translate_rounded,
        const Color(0xFF06B6D4),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 780;
        final cardW = wide ? (constraints.maxWidth - 20) / 3 : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in pillars)
              Container(
                width: cardW,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0E1320) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.09)
                        : const Color(0xFFE6DFD6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: item.$4.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(item.$3, size: 19, color: item.$4),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      item.$1,
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.$2,
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 12.8,
                        height: 1.5,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _OriginAndArchiveSection extends StatelessWidget {
  const _OriginAndArchiveSection({
    required this.people,
    required this.items,
    required this.locale,
    required this.originLabel,
  });

  final People people;
  final List<HeritageItem> items;
  final String locale;
  final String originLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  originLabel,
                  style: GoogleFonts.beVietnamPro(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  (locale == 'vi' ? people.originVi : people.originEn) ??
                      'Dân tộc có bề dày lịch sử và di sản ngôn ngữ độc đáo tại Việt Nam.',
                  style: GoogleFonts.beVietnamPro(fontSize: 13.5, height: 1.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Tư liệu lưu trữ & Hồ sơ bài viết',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Tư liệu đang được đồng bộ và cập nhật từ cộng đồng & chuyên gia ngôn ngữ học.',
              ),
            ),
          )
        else
          for (final item in items)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      locale == 'vi' ? item.titleVi : item.titleEn,
                      style: GoogleFonts.beVietnamPro(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      locale == 'vi' ? item.bodyVi : item.bodyEn,
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 13.2,
                        height: 1.48,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
