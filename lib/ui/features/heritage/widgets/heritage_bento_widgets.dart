import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../domain/models/models.dart';
import '../../../core/app_theme.dart';
import '../data/ethnic_encyclopedia.dart';

/// Pulsing status indicator badge in Enterprise/Linear style.
class EnterpriseStatusPill extends StatelessWidget {
  const EnterpriseStatusPill({
    required this.label,
    required this.color,
    this.compact = false,
    super.key,
  });

  final String label;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 6 : 7,
            height: compact ? 6 : 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.65),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.beVietnamPro(
              fontSize: compact ? 10.5 : 11,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark-luxury Enterprise Bento Hero Banner for the 10-Ethnic Heritage Atlas.
class EnterpriseHeritageHero extends StatelessWidget {
  const EnterpriseHeritageHero({
    required this.totalPeoples,
    required this.onOpenMatrix,
    required this.onOpenCham,
    super.key,
  });

  final int totalPeoples;
  final VoidCallback onOpenMatrix;
  final VoidCallback onOpenCham;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF060813),
            Color(0xFF10172A),
            Color(0xFF281218),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Mesh glow orbs
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF6366F1).withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -20,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.primaryColor.withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EnterpriseStatusPill(
                  label: 'BÁCH KHOA DI SẢN SỐ · $totalPeoples DÂN TỘC',
                  color: const Color(0xFF10B981),
                ),
                const SizedBox(height: 12),
                Text(
                  'Kho tri thức Ngôn ngữ & Văn hóa bản địa',
                  style: GoogleFonts.literata(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.2,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tổng hợp 5 ngữ hệ, hệ chữ viết cổ – hiện đại, tư liệu sử thi và độ sẵn sàng mô hình AI bảo tồn cho $totalPeoples dân tộc Việt Nam.',
                  style: GoogleFonts.beVietnamPro(
                    fontSize: 12.5,
                    height: 1.48,
                    color: const Color(0xFFCBD5E1),
                  ),
                ),
                const SizedBox(height: 14),
                // Bento KPI Strip
                LayoutBuilder(
                  builder: (context, constraints) {
                    final twoCol = constraints.maxWidth >= 320;
                    final itemWidth = twoCol
                        ? (constraints.maxWidth - 8) / 2
                        : constraints.maxWidth;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _MiniTelemetryTile(
                          width: itemWidth,
                          value: '$totalPeoples dân tộc',
                          label: '5 ngữ hệ chính',
                          accent: const Color(0xFF06B6D4),
                        ),
                        _MiniTelemetryTile(
                          width: itemWidth,
                          value: '94,817+ cặp',
                          label: 'Ngữ liệu xác minh',
                          accent: const Color(0xFF10B981),
                        ),
                        _MiniTelemetryTile(
                          width: itemWidth,
                          value: '5 hệ văn tự',
                          label: 'Latin, Akhar, Khmr, Hans, Lao',
                          accent: const Color(0xFFA855F7),
                        ),
                        _MiniTelemetryTile(
                          width: itemWidth,
                          value: 'NLLB + Whisper',
                          label: 'LoRA + LangID 96–99%',
                          accent: const Color(0xFFD5A34A),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      onPressed: onOpenMatrix,
                      icon: const Icon(Icons.table_chart_rounded, size: 16),
                      label: Text(
                        'Ma trận $totalPeoples dân tộc',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE2E8F0),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      onPressed: onOpenCham,
                      icon: const Text(
                        'ꨀ',
                        style: TextStyle(
                          fontSize: 15,
                          color: Color(0xFFFFE082),
                        ),
                      ),
                      label: const Text(
                        'Chữ Akhar Thrah',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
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

class _MiniTelemetryTile extends StatelessWidget {
  const _MiniTelemetryTile({
    required this.width,
    required this.value,
    required this.label,
    required this.accent,
  });

  final double width;
  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.beVietnamPro(
              fontSize: 10.5,
              color: const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Bento Card for each ethnic group with hover micro-lift & deep metadata.
class HeritagePeopleBentoCard extends StatefulWidget {
  const HeritagePeopleBentoCard({
    required this.people,
    required this.profile,
    required this.locale,
    required this.isSelectedForFeed,
    required this.showFeedFilterAction,
    required this.onTapCard,
    required this.onOpenDetail,
    super.key,
  });

  final People people;
  final EthnicProfile? profile;
  final String locale;
  final bool isSelectedForFeed;
  final bool showFeedFilterAction;
  final VoidCallback onTapCard;
  final VoidCallback onOpenDetail;

  @override
  State<HeritagePeopleBentoCard> createState() =>
      _HeritagePeopleBentoCardState();
}

class _HeritagePeopleBentoCardState extends State<HeritagePeopleBentoCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final p = widget.people;
    final prof = widget.profile;
    final accent = prof?.accentColor ?? theme.colorScheme.primary;
    final name = widget.locale == 'vi' ? p.nameVi : p.nameEn;
    final region = widget.locale == 'vi' ? p.regionVi : p.regionEn;
    final cleanInitial =
        name.replaceFirst('Người ', '').characters.firstOrNull ?? 'D';

    final baseBg = isDark ? const Color(0xFF0E1320) : Colors.white;
    final borderColor = widget.isSelectedForFeed
        ? accent
        : _hovered
            ? accent.withValues(alpha: 0.65)
            : (isDark
                ? Colors.white.withValues(alpha: 0.09)
                : const Color(0xFFE5DFD7));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: baseBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: widget.isSelectedForFeed || _hovered ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: _hovered || widget.isSelectedForFeed
                  ? accent.withValues(alpha: isDark ? 0.22 : 0.12)
                  : Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: _hovered ? 20 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.onTapCard,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            accent.withValues(alpha: 0.24),
                            accent.withValues(alpha: 0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        cleanInitial,
                        style: GoogleFonts.literata(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  style: GoogleFonts.beVietnamPro(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              if (prof != null)
                                Text(
                                  prof.population,
                                  style: GoogleFonts.beVietnamPro(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${p.family} · ${p.languageCode.toUpperCase()}',
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  region,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    fontSize: 12.2,
                    height: 1.4,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
                  ),
                ),
                if (prof != null) ...[
                  const SizedBox(height: 10),
                  // Glyph & corpus bar
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : const Color(0xFFF8F5EF),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.07)
                            : const Color(0xFFEBE4DB),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            prof.scriptGlyphs,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            prof.corpusStats,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.78),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      EnterpriseStatusPill(
                        label: prof.aiStatusLabel,
                        color: prof.aiStatusColor,
                        compact: true,
                      ),
                      for (final tag in prof.highlights.take(2))
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : const Color(0xFFF3EFEA),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            tag,
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (widget.showFeedFilterAction)
                      Text(
                        widget.isSelectedForFeed
                            ? 'Đang lọc Kênh Di Sản'
                            : 'Chạm thẻ để lọc Kênh Di Sản',
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: widget.isSelectedForFeed
                              ? accent
                              : theme.colorScheme.onSurface
                                  .withValues(alpha: 0.5),
                        ),
                      )
                    else
                      Text(
                        'Chữ viết · Câu mẫu · Di sản',
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 11,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5),
                        ),
                      ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: widget.onOpenDetail,
                      icon: const Icon(Icons.auto_stories_rounded, size: 15),
                      label: const Text(
                        'Hồ sơ chi tiết',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive comparison matrix modal for all 10 ethnic groups.
void showEthnicComparisonMatrix(
  BuildContext context, {
  required List<People> peoples,
  required ValueChanged<String> onSelectSlug,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: isDark ? const Color(0xFF0B101D) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        minChildSize: 0.5,
        builder: (ctx, scrollController) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.analytics_outlined,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ma trận Năng lực ${peoples.length} Dân tộc',
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'So sánh Ngữ hệ · Chữ viết · Dịch máy · LangID · Speech/OCR',
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 11.5,
                              color: Theme.of(ctx)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 42,
                      dataRowMinHeight: 48,
                      dataRowMaxHeight: 60,
                      columnSpacing: 18,
                      columns: const [
                        DataColumn(label: Text('Dân tộc')),
                        DataColumn(label: Text('Mã')),
                        DataColumn(label: Text('Ngữ hệ')),
                        DataColumn(label: Text('Dịch máy (MT)')),
                        DataColumn(label: Text('LangID')),
                        DataColumn(label: Text('Ngữ liệu / Mô hình')),
                      ],
                      rows: [
                        for (final p in peoples)
                          _buildMatrixRow(ctx, p, onSelectSlug),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

DataRow _buildMatrixRow(
  BuildContext ctx,
  People p,
  ValueChanged<String> onSelectSlug,
) {
  final prof = EthnicEncyclopedia.bySlug(p.slug);
  return DataRow(
    onSelectChanged: (_) {
      Navigator.of(ctx).pop();
      onSelectSlug(p.slug);
    },
    cells: [
      DataCell(
        Text(
          p.nameVi,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      DataCell(Text(p.languageCode.toUpperCase())),
      DataCell(Text(prof?.familyGroup ?? p.family)),
      DataCell(
        Icon(
          (prof?.supportsMt ?? false)
              ? Icons.check_circle_rounded
              : Icons.hourglass_bottom_rounded,
          size: 18,
          color: (prof?.supportsMt ?? false)
              ? const Color(0xFF10B981)
              : const Color(0xFFF59E0B),
        ),
      ),
      DataCell(
        Icon(
          (prof?.supportsLangId ?? false)
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 18,
          color: (prof?.supportsLangId ?? false)
              ? const Color(0xFF06B6D4)
              : Colors.grey,
        ),
      ),
      DataCell(Text(prof?.corpusStats ?? '-')),
    ],
  );
}
