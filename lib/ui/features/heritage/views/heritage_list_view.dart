import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ngon_sac_viet/l10n/app_localizations.dart';

import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/async_value_view.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../data/ethnic_encyclopedia.dart';
import '../widgets/heritage_bento_widgets.dart';
import 'heritage_feed_pane.dart';

class HeritageListView extends ConsumerStatefulWidget {
  const HeritageListView({super.key});

  @override
  ConsumerState<HeritageListView> createState() => _HeritageListViewState();
}

class _HeritageListViewState extends ConsumerState<HeritageListView> {
  bool _showSocialFeed = true;
  String _selectedFamily = 'Tất cả';
  String _feedFilterSlug = 'all';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesQuery(People people, EthnicProfile? profile, String query) {
    if (query.isEmpty) return true;
    final haystack = [
      people.nameVi,
      people.nameEn,
      people.regionVi,
      people.regionEn,
      people.family,
      people.languageCode,
      if (profile != null) ...[
        profile.familyGroup,
        profile.scriptName,
        profile.scriptGlyphs,
        ...profile.highlights,
      ],
    ].join(' ').toLowerCase();
    return haystack.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final locale = ref.watch(settingsViewModelProvider).locale.languageCode;
    final peoplesAsync = ref.watch(peoplesProvider);

    return AsyncValueView(
      value: peoplesAsync,
      builder: (rows) {
        if (rows.isEmpty) return Center(child: Text(l10n.emptyPeoples));

        final query = _searchController.text.trim().toLowerCase();
        final filteredRows = rows.where((people) {
          final prof = EthnicEncyclopedia.bySlug(people.slug);
          final matchesFamily =
              _selectedFamily == 'Tất cả' ||
              (prof?.familyGroup ?? people.family) == _selectedFamily;
          return matchesFamily && _matchesQuery(people, prof, query);
        }).toList();

        final isWide = MediaQuery.sizeOf(context).width >= 960;

        if (!isWide) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      const ButtonSegment<bool>(
                        value: true,
                        icon: Icon(Icons.dynamic_feed_rounded, size: 17),
                        label: Text(
                          'Kênh Di sản',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment<bool>(
                        value: false,
                        icon: const Icon(Icons.auto_stories_rounded, size: 17),
                        label: Text(
                          '${rows.length} Dân tộc',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {_showSocialFeed},
                    onSelectionChanged: (selection) {
                      setState(() => _showSocialFeed = selection.first);
                    },
                  ),
                ),
              ),
              Expanded(
                child: _showSocialFeed
                    ? HeritageFeedPane(
                        peoples: rows,
                        externalPeopleSlug: _feedFilterSlug,
                        onPeopleFilterChanged: (slug) => _feedFilterSlug = slug,
                      )
                    : _buildExplorePane(
                        context,
                        rows: rows,
                        filteredRows: filteredRows,
                        locale: locale,
                        isDark: isDark,
                        filterFeedOnTap: false,
                      ),
              ),
            ],
          );
        }

        // Enterprise 2-column Studio Split Portal on Desktop
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 58,
                    child: HeritageFeedPane(
                      peoples: rows,
                      embeddedInScroll: true,
                      externalPeopleSlug: _feedFilterSlug,
                      onPeopleFilterChanged: (slug) =>
                          setState(() => _feedFilterSlug = slug),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 42,
                    child: _buildExplorePane(
                      context,
                      rows: rows,
                      filteredRows: filteredRows,
                      locale: locale,
                      isDark: isDark,
                      embeddedInScroll: true,
                      filterFeedOnTap: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildExplorePane(
    BuildContext context, {
    required List<People> rows,
    required List<People> filteredRows,
    required String locale,
    required bool isDark,
    bool embeddedInScroll = false,
    bool filterFeedOnTap = false,
  }) {
    final theme = Theme.of(context);
    final items = <Widget>[
      EnterpriseHeritageHero(
        totalPeoples: rows.length,
        onOpenMatrix: () => showEthnicComparisonMatrix(
          context,
          peoples: rows,
          onSelectSlug: (slug) => context.go('/heritage/$slug'),
        ),
        onOpenCham: () => context.go('/heritage/cham'),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Tìm dân tộc, ngữ hệ, chữ cổ, di sản UNESCO...',
          hintStyle: TextStyle(
            fontSize: 13.5,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 11,
          ),
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: EthnicEncyclopedia.familyFilters.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final fam = EthnicEncyclopedia.familyFilters[index];
            final isSelected = fam == _selectedFamily;
            return ChoiceChip(
              label: Text(
                fam,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? theme.colorScheme.onPrimaryContainer
                      : theme.colorScheme.onSurface,
                ),
              ),
              visualDensity: VisualDensity.compact,
              selected: isSelected,
              selectedColor: theme.colorScheme.primaryContainer,
              backgroundColor: theme.colorScheme.surface,
              side: BorderSide(
                color: isSelected
                    ? theme.colorScheme.primary.withValues(alpha: 0.45)
                    : theme.dividerColor.withValues(alpha: 0.5),
              ),
              checkmarkColor: theme.colorScheme.primary,
              onSelected: (selected) {
                if (selected) setState(() => _selectedFamily = fam);
              },
            );
          },
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Text(
              'Hồ sơ ${filteredRows.length}/${rows.length} dân tộc',
              style: GoogleFonts.beVietnamPro(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (filterFeedOnTap && _feedFilterSlug != 'all')
            TextButton.icon(
              onPressed: () => setState(() => _feedFilterSlug = 'all'),
              icon: const Icon(Icons.filter_alt_off_rounded, size: 15),
              label: const Text('Bỏ lọc feed'),
            ),
        ],
      ),
      const SizedBox(height: 10),
      if (filteredRows.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 32,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 8),
                const Text('Không tìm thấy dân tộc phù hợp bộ lọc.'),
              ],
            ),
          ),
        )
      else
        for (final people in filteredRows) ...[
          HeritagePeopleBentoCard(
            people: people,
            profile: EthnicEncyclopedia.bySlug(people.slug),
            locale: locale,
            isSelectedForFeed: filterFeedOnTap && _feedFilterSlug == people.slug,
            showFeedFilterAction: filterFeedOnTap,
            onTapCard: () {
              if (filterFeedOnTap) {
                setState(
                  () => _feedFilterSlug =
                      _feedFilterSlug == people.slug ? 'all' : people.slug,
                );
              } else {
                context.go('/heritage/${people.slug}');
              }
            },
            onOpenDetail: () => context.go('/heritage/${people.slug}'),
          ),
          const SizedBox(height: 10),
        ],
    ];

    if (embeddedInScroll) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: items,
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: items,
    );
  }
}
