import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ngon_sac_viet/l10n/app_localizations.dart';

import '../../../../domain/language_order.dart';
import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/app_feedback.dart';
import '../../../core/app_theme.dart';
import '../../auth/view_models/auth_session.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../view_models/contribute_view_model.dart';

class ContributeView extends ConsumerStatefulWidget {
  const ContributeView({super.key});

  @override
  ConsumerState<ContributeView> createState() => _ContributeViewState();
}

class _ContributeViewState extends ConsumerState<ContributeView> {
  final _sourceController = TextEditingController();
  final _targetController = TextEditingController();
  final _noteController = TextEditingController();
  final _searchController = TextEditingController();
  String? _selectedLanguageCode;
  String _historyFilter = 'all';
  String _searchQuery = '';
  int _page = 0;
  bool _saving = false;
  bool _syncing = false;
  bool _uploadingAvatar = false;
  Contribution? _editing;

  static const _pageSize = 8;

  @override
  void dispose() {
    _sourceController.dispose();
    _targetController.dispose();
    _noteController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncQuietly());
  }

  Future<void> _syncQuietly() async {
    final profile = ref.read(sessionProfileProvider);
    if (!profile.isSignedIn) return;
    await ref.read(contributeViewModelProvider.notifier).syncMine();
  }

  bool get _isDesktop => MediaQuery.sizeOf(context).width >= 900;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settings = ref.watch(settingsViewModelProvider);
    final settingsNotifier = ref.read(settingsViewModelProvider.notifier);
    final locale = settings.locale.languageCode;
    final languagesAsync = ref.watch(languagesProvider);
    final lessonsAsync = ref.watch(lessonsProvider);
    final savedContributions = ref.watch(contributionsProvider);
    final profile = ref.watch(sessionProfileProvider);
    final vm = ref.read(contributeViewModelProvider.notifier);

    final languages = languagesAsync.asData?.value ?? const <Language>[];
    final lessons = lessonsAsync.asData?.value ?? const <Lesson>[];
    final needs = vm.priorityNeeds(languages: languages, lessons: lessons);
    final allRows = savedContributions.asData?.value ?? const <Contribution>[];
    final stats = vm.statsFor(allRows);
    final langName = {
      for (final lang in languages) lang.code: locale == 'vi' ? lang.nameVi : lang.nameEn,
    };

    final filtered = _filterRows(allRows)
      ..sort((a, b) {
        final aAt = a.createdAt ?? '';
        final bAt = b.createdAt ?? '';
        final byDate = bAt.compareTo(aAt);
        if (byDate != 0) return byDate;
        return b.clientId.compareTo(a.clientId);
      });

    final pageCount = filtered.isEmpty ? 1 : ((filtered.length - 1) ~/ _pageSize) + 1;
    final safePage = _page.clamp(0, pageCount - 1);
    if (safePage != _page) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _page = safePage);
      });
    }
    final pageRows = filtered.skip(safePage * _pageSize).take(_pageSize).toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, _isDesktop ? 24 : 32),
      children: [
            _ProfileHeader(
              profile: profile,
              avatarUrl: (profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty)
                  ? ref.read(apiClientProvider).resolveUrl(profile.avatarUrl!)
                  : null,
              uploadingAvatar: _uploadingAvatar,
              onChangeAvatar: profile.isSignedIn ? _pickAndUploadAvatar : null,
              settings: settings,
              desktop: _isDesktop,
              onLogin: () => context.go('/login?next=/contribute'),
              onRegister: () => context.go('/register'),
              onAdmin: profile.isStaff ? () => context.push('/admin') : null,
              onOpenSettings: () => context.push('/settings'),
              onLogout: profile.isSignedIn
                  ? () async {
                      await ref.read(authSessionProvider.notifier).logout();
                      if (!context.mounted) return;
                      _show('Đã đăng xuất.', tone: AppFeedbackTone.success);
                    }
                  : null,
              onSync: profile.isSignedIn ? () => _syncNow(notify: true) : null,
              onThemeChanged: (mode) => settingsNotifier.setTheme(mode),
              onLocaleChanged: (loc) => settingsNotifier.setLocale(loc),
              syncing: _syncing,
            ),
            const SizedBox(height: 14),
            _CampaignCard(
              isDark: isDark,
              needs: needs,
              locale: locale,
              onContribute: (code) {
                _selectedLanguageCode = code;
                _openContributeOrLogin(languagesAsync, locale, l10n);
              },
              onPrimary: () => _openContributeOrLogin(languagesAsync, locale, l10n),
            ),
            const SizedBox(height: 18),
            Text(
              'Thống kê của bạn',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 10),
            _StatsSection(stats: stats, desktop: _isDesktop),
            const SizedBox(height: 18),
            if (_isDesktop)
              _DesktopToolbar(
                filter: _historyFilter,
                searchController: _searchController,
                onFilter: (value) => setState(() {
                  _historyFilter = value;
                  _page = 0;
                }),
                onSearch: (value) => setState(() {
                  _searchQuery = value.trim().toLowerCase();
                  _page = 0;
                }),
                onAdd: () => _openContributeOrLogin(languagesAsync, locale, l10n),
              )
            else ...[
              _MobileFilters(
                filter: _historyFilter,
                onFilter: (value) => setState(() {
                  _historyFilter = value;
                  _page = 0;
                }),
              ),
              const SizedBox(height: 10),
              _MobileSearchBar(
                controller: _searchController,
                onChanged: (value) => setState(() {
                  _searchQuery = value.trim().toLowerCase();
                  _page = 0;
                }),
              ),
            ],
            const SizedBox(height: 14),
            savedContributions.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Text('$error'),
              data: (_) {
                if (filtered.isEmpty) {
                  return _EmptyState(
                    signedIn: profile.isSignedIn,
                    onAdd: () => _openContributeOrLogin(languagesAsync, locale, l10n),
                  );
                }
                if (_isDesktop) {
                  return _DesktopTable(
                    rows: pageRows,
                    startIndex: safePage * _pageSize,
                    langName: langName,
                    total: filtered.length,
                    page: safePage,
                    pageCount: pageCount,
                    onPage: (page) => setState(() => _page = page),
                    onDetail: _showDetail,
                    onEdit: (row) => _openEdit(row, languagesAsync, locale, l10n),
                    onDelete: _confirmDelete,
                    onCopy: _copyText,
                  );
                }
                return Column(
                  children: [
                    for (var i = 0; i < pageRows.length; i++)
                      _MobileContributionCard(
                        index: safePage * _pageSize + i + 1,
                        row: pageRows[i],
                        languageLabel: langName[pageRows[i].languageCode] ?? pageRows[i].languageCode,
                        onOpen: () => _showDetail(pageRows[i], langName),
                        onEdit: () => _openEdit(pageRows[i], languagesAsync, locale, l10n),
                        onDelete: () => _confirmDelete(pageRows[i]),
                      ),
                    const SizedBox(height: 8),
                    _ListFooter(
                      total: filtered.length,
                      page: safePage,
                      pageCount: pageCount,
                      onPage: (page) => setState(() => _page = page),
                    ),
                  ],
                );
              },
            ),
          ],
        );
  }

  Future<void> _pickAndUploadAvatar() async {
    if (_uploadingAvatar) return;
    PlatformFile? file = null;
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty || !mounted) return;
      file = picked.files.single;
    } catch (e) {
      if (!mounted) return;
      _show('Không mở được ảnh ($e)', tone: AppFeedbackTone.error);
      return;
    }
    if (file == null) return;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      _show('Không đọc được ảnh đã chọn.', tone: AppFeedbackTone.error);
      return;
    }
    setState(() => _uploadingAvatar = true);
    try {
      final api = ref.read(apiClientProvider);
      final (user, avatarUrl, bio) = await api.guard(
        api.uploadAvatar(bytes: bytes, filename: file.name),
      );
      await ref.read(sessionProfileProvider.notifier).save(
            id: user.id,
            displayName: user.displayName,
            email: user.email,
            role: user.role,
            avatarUrl: avatarUrl ?? '',
            bio: bio ?? '',
          );
      if (!mounted) return;
      _show('Đã cập nhật ảnh đại diện!', tone: AppFeedbackTone.success);
    } catch (error) {
      if (!mounted) return;
      _show('Không thể đổi ảnh đại diện: $error', tone: AppFeedbackTone.error);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  List<Contribution> _filterRows(List<Contribution> rows) {
    return rows.where((row) {
      if (_historyFilter != 'all' && row.status != _historyFilter) return false;
      if (_searchQuery.isEmpty) return true;
      final hay = '${row.sourceText} ${row.targetText} ${row.note ?? ''} ${row.languageCode}'
          .toLowerCase();
      return hay.contains(_searchQuery);
    }).toList();
  }

  Future<void> _openContributeOrLogin(
    AsyncValue<List<Language>> languagesAsync,
    String locale,
    AppLocalizations l10n, {
    Contribution? editing,
  }) async {
    final profile = ref.read(sessionProfileProvider);
    if (!profile.isSignedIn) {
      final go = await showAppConfirm(
        context,
        title: 'Cần đăng nhập',
        message: 'Bạn có thể xem thống kê trên máy, nhưng gửi đóng góp cần tài khoản.',
        confirmLabel: 'Đăng nhập',
        cancelLabel: 'Để sau',
      );
      if (go && mounted) context.go('/login?next=/contribute');
      return;
    }
    if (!mounted) return;
    _editing = editing;
    if (editing != null) {
      _selectedLanguageCode = editing.languageCode;
      _sourceController.text = editing.sourceText;
      _targetController.text = editing.targetText;
      _noteController.text = editing.note ?? '';
    }
    _showContributeModal(context, languagesAsync, locale, l10n);
  }

  void _openEdit(
    Contribution row,
    AsyncValue<List<Language>> languagesAsync,
    String locale,
    AppLocalizations l10n,
  ) {
    if (row.status != 'pending') {
      _show('Chỉ chỉnh sửa được câu đang chờ duyệt.', tone: AppFeedbackTone.warning);
      return;
    }
    _openContributeOrLogin(languagesAsync, locale, l10n, editing: row);
  }

  Future<void> _confirmDelete(Contribution row) async {
    if (row.status != 'pending') {
      _show('Chỉ xóa được câu đang chờ duyệt.', tone: AppFeedbackTone.warning);
      return;
    }
    final ok = await showAppConfirm(
      context,
      title: 'Xóa câu đóng góp?',
      message: 'Câu “${row.sourceText}” sẽ bị xóa khỏi máy này.',
      confirmLabel: 'Xóa',
      cancelLabel: 'Hủy',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await ref.read(contributeViewModelProvider.notifier).deleteContribution(row);
    if (!mounted) return;
    if (error != null) {
      _show(error, tone: AppFeedbackTone.error);
      return;
    }
    _show('Đã xóa câu đóng góp.', tone: AppFeedbackTone.success);
  }

  void _showDetail(Contribution row, [Map<String, String>? langName]) {
    final languages = ref.read(languagesProvider).asData?.value ?? const <Language>[];
    final locale = ref.read(settingsViewModelProvider).locale.languageCode;
    final names = langName ??
        {
          for (final lang in languages) lang.code: locale == 'vi' ? lang.nameVi : lang.nameEn,
        };
    showAppPanel<void>(
      context: context,
      maxWidth: 520,
      builder: (context) {
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Chi tiết đóng góp',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _LanguageBadge(names[row.languageCode] ?? row.languageCode),
                    _StatusBadge(status: row.status),
                  ],
                ),
                const SizedBox(height: 16),
                _DetailBlock(label: 'Câu tiếng dân tộc', value: row.sourceText),
                const SizedBox(height: 12),
                _DetailBlock(label: 'Nghĩa tiếng Việt', value: row.targetText),
                const SizedBox(height: 12),
                _DetailBlock(
                  label: 'Nguồn xác nhận',
                  value: (row.note == null || row.note!.trim().isEmpty)
                      ? 'Chưa có nguồn xác nhận'
                      : row.note!,
                ),
                if (row.reviewNote != null && row.reviewNote!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _DetailBlock(label: 'Phản hồi duyệt', value: row.reviewNote!),
                ],
                const SizedBox(height: 12),
                _DetailBlock(
                  label: 'Ngày gửi',
                  value: _formatDate(row.createdAt),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _show('Đã sao chép.', tone: AppFeedbackTone.success);
  }

  Future<void> _syncNow({bool notify = false}) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final error = await ref.read(contributeViewModelProvider.notifier).syncMine();
    if (!mounted) return;
    setState(() => _syncing = false);
    if (!notify) return;
    if (error == 'login_required') {
      context.go('/login?next=/contribute');
      return;
    }
    if (error != null) {
      _show(error, tone: AppFeedbackTone.error);
      return;
    }
    _show('Đã đồng bộ đóng góp.', tone: AppFeedbackTone.success);
  }

  void _showContributeModal(
    BuildContext context,
    AsyncValue<List<Language>> languagesAsync,
    String locale,
    AppLocalizations l10n,
  ) {
    showAppPanel<void>(
      context: context,
      maxWidth: 520,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _editing == null ? 'Đóng góp câu đối chiếu' : 'Chỉnh sửa câu đóng góp',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            _editing = null;
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    Text(
                      'Ngôn ngữ dân tộc ↔ tiếng Việt. Ghi rõ nguồn xác nhận nếu có.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const _ModalFieldLabel('Ngôn ngữ dân tộc'),
                    languagesAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (error, _) => Text('$error'),
                      data: (rows) {
                        final ethnic = sortedForTranslate(rows)
                            .where((row) => row.role == 'ethnic')
                            .toList();
                        if (ethnic.isEmpty) return Text(l10n.emptyPeoples);
                        final codes = {for (final row in ethnic) row.code};
                        final selected = codes.contains(_selectedLanguageCode)
                            ? _selectedLanguageCode
                            : ethnic.first.code;
                        if (_selectedLanguageCode != selected) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              setModalState(() => _selectedLanguageCode = selected);
                            }
                          });
                        }
                        return DropdownMenu<String>(
                          key: ValueKey('contrib-lang-$selected'),
                          initialSelection: selected,
                          expandedInsets: EdgeInsets.zero,
                          menuHeight: 280,
                          hintText: 'Chọn ngôn ngữ dân tộc',
                          inputDecorationTheme: const InputDecorationTheme(
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          dropdownMenuEntries: [
                            for (final row in ethnic)
                              DropdownMenuEntry(
                                value: row.code,
                                label: locale == 'vi' ? row.nameVi : row.nameEn,
                              ),
                          ],
                          onSelected: (value) {
                            if (value == null) return;
                            setModalState(() => _selectedLanguageCode = value);
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    _ModalFieldLabel(l10n.sourceText),
                    TextField(
                      controller: _sourceController,
                      minLines: 3,
                      maxLines: 6,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: const InputDecoration(
                        hintText: 'Ví dụ: Kơi nyơh lĭ oas?',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ModalFieldLabel(l10n.targetText),
                    TextField(
                      controller: _targetController,
                      minLines: 3,
                      maxLines: 6,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: const InputDecoration(
                        hintText: 'Ví dụ: Bạn có khỏe không?',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const _ModalFieldLabel('Ghi chú nguồn'),
                    TextField(
                      controller: _noteController,
                      minLines: 2,
                      maxLines: 4,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: const InputDecoration(
                        hintText: 'Già làng / vùng / ngữ cảnh — ví dụ: già làng Buôn Đôn xác nhận',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _saving ? null : () async => _save(l10n),
                      child: Text(
                        _saving
                            ? l10n.loading
                            : (_editing == null ? 'Gửi đóng góp' : 'Lưu chỉnh sửa'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      _editing = null;
    });
  }

  Future<void> _save(AppLocalizations l10n) async {
    final language = _selectedLanguageCode;
    if (language == null) {
      _show('Vui lòng chọn ngôn ngữ dân tộc');
      return;
    }
    setState(() => _saving = true);
    final error = await ref.read(contributeViewModelProvider.notifier).savePending(
          ContributeSaveInput(
            languageCode: language,
            sourceText: _sourceController.text,
            targetText: _targetController.text,
            note: _noteController.text,
            existing: _editing,
          ),
        );
    if (!mounted) return;
    if (error == 'login_required') {
      setState(() => _saving = false);
      Navigator.of(context, rootNavigator: true).pop();
      context.go('/login?next=/contribute');
      return;
    }
    if (error != null) {
      setState(() => _saving = false);
      _show(error, tone: AppFeedbackTone.error);
      return;
    }
    final wasEdit = _editing != null;
    setState(() {
      _sourceController.clear();
      _targetController.clear();
      _noteController.clear();
      _editing = null;
      _saving = false;
    });
    Navigator.of(context, rootNavigator: true).pop();
    _show(
      wasEdit ? 'Đã lưu chỉnh sửa.' : 'Đã gửi đóng góp. Chờ rà soát.',
      tone: AppFeedbackTone.success,
    );
  }

  void _show(String message, {AppFeedbackTone tone = AppFeedbackTone.info}) {
    showAppSnack(context, message, tone: tone);
  }
}

String _formatDate(String? raw) {
  final dt = DateTime.tryParse(raw ?? '');
  if (dt == null) return '—';
  final local = dt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
}

String _deltaLabel(int delta) {
  if (delta <= 0) return '— so với 7 ngày trước';
  return '↑ +$delta so với 7 ngày trước';
}

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.stats, required this.desktop});

  final ContributeStats stats;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _StatMetricCard(
        title: 'Tổng số câu',
        value: '${stats.total}',
        delta: _deltaLabel(stats.totalDelta),
        icon: Icons.list_alt,
        accent: AppTheme.primaryColor,
      ),
      _StatMetricCard(
        title: 'Đã duyệt',
        value: '${stats.approved}',
        delta: _deltaLabel(stats.approvedDelta),
        icon: Icons.check_circle_outline,
        accent: AppTheme.accentJade,
      ),
      _StatMetricCard(
        title: 'Chờ duyệt',
        value: '${stats.pending}',
        delta: _deltaLabel(stats.pendingDelta),
        icon: Icons.hourglass_top,
        accent: AppTheme.accentAmber,
      ),
      _StatMetricCard(
        title: 'Từ chối',
        value: '${stats.rejected}',
        delta: _deltaLabel(stats.rejectedDelta),
        icon: Icons.block,
        accent: const Color(0xFF8B261E),
      ),
    ];

    if (desktop) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: cards[i]),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 10),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 10),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }
}

class _StatMetricCard extends StatelessWidget {
  const _StatMetricCard({
    required this.title,
    required this.value,
    required this.delta,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final String delta;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.35)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -4,
            bottom: -8,
            child: Icon(icon, size: 54, color: accent.withValues(alpha: 0.08)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: accent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                delta,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  color: delta.startsWith('↑')
                      ? AppTheme.accentJade
                      : theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DesktopToolbar extends StatelessWidget {
  const _DesktopToolbar({
    required this.filter,
    required this.searchController,
    required this.onFilter,
    required this.onSearch,
    required this.onAdd,
  });

  final String filter;
  final TextEditingController searchController;
  final ValueChanged<String> onFilter;
  final ValueChanged<String> onSearch;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in const [
                ('all', 'Tất cả'),
                ('pending', 'Chờ duyệt'),
                ('approved', 'Đã duyệt'),
                ('rejected', 'Từ chối'),
              ])
                _FilterPill(
                  label: item.$2,
                  selected: filter == item.$1,
                  onTap: () => onFilter(item.$1),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 240,
          child: TextField(
            controller: searchController,
            onChanged: onSearch,
            decoration: InputDecoration(
              hintText: 'Tìm kiếm câu...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ),
        const SizedBox(width: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Đóng góp mới', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

class _MobileFilters extends StatelessWidget {
  const _MobileFilters({required this.filter, required this.onFilter});

  final String filter;
  final ValueChanged<String> onFilter;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in const [
            ('all', 'Tất cả'),
            ('pending', 'Chờ duyệt'),
            ('approved', 'Đã duyệt'),
            ('rejected', 'Từ chối'),
          ]) ...[
            _FilterPill(
              label: item.$2,
              selected: filter == item.$1,
              onTap: () => onFilter(item.$1),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _MobileSearchBar extends StatelessWidget {
  const _MobileSearchBar({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Tìm kiếm câu đối chiếu...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: const Icon(Icons.tune_rounded),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.primaryColor : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AppTheme.primaryColor
                  : Theme.of(context).dividerColor.withValues(alpha: 0.5),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopTable extends StatelessWidget {
  const _DesktopTable({
    required this.rows,
    required this.startIndex,
    required this.langName,
    required this.total,
    required this.page,
    required this.pageCount,
    required this.onPage,
    required this.onDetail,
    required this.onEdit,
    required this.onDelete,
    required this.onCopy,
  });

  final List<Contribution> rows;
  final int startIndex;
  final Map<String, String> langName;
  final int total;
  final int page;
  final int pageCount;
  final ValueChanged<int> onPage;
  final void Function(Contribution row, Map<String, String> langName) onDetail;
  final ValueChanged<Contribution> onEdit;
  final ValueChanged<Contribution> onDelete;
  final ValueChanged<String> onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: MediaQuery.sizeOf(context).width - 64),
              child: DataTable(
                headingRowHeight: 48,
                dataRowMinHeight: 64,
                dataRowMaxHeight: 88,
                columns: const [
                  DataColumn(label: Text('STT')),
                  DataColumn(label: Text('Ngôn ngữ dân tộc')),
                  DataColumn(label: Text('Câu tiếng dân tộc')),
                  DataColumn(label: Text('Nghĩa tiếng Việt')),
                  DataColumn(label: Text('Nguồn xác nhận')),
                  DataColumn(label: Text('Trạng thái')),
                  DataColumn(label: Text('Ngày gửi')),
                  DataColumn(label: Text('')),
                ],
                rows: [
                  for (var i = 0; i < rows.length; i++)
                    DataRow(
                      cells: [
                        DataCell(Text('${startIndex + i + 1}')),
                        DataCell(
                          _LanguageBadge(langName[rows[i].languageCode] ?? rows[i].languageCode),
                        ),
                        DataCell(
                          SizedBox(
                            width: 180,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    rows[i].sourceText,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Sao chép',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => onCopy(rows[i].sourceText),
                                  icon: const Icon(Icons.copy_rounded, size: 16),
                                ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 160,
                            child: Text(
                              rows[i].targetText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 140,
                            child: Text(
                              (rows[i].note == null || rows[i].note!.trim().isEmpty)
                                  ? 'Chưa có nguồn xác nhận'
                                  : rows[i].note!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ),
                        DataCell(_StatusBadge(status: rows[i].status)),
                        DataCell(Text(_formatDate(rows[i].createdAt))),
                        DataCell(
                          _RowMenu(
                            canEdit: rows[i].status == 'pending',
                            onDetail: () => onDetail(rows[i], langName),
                            onEdit: () => onEdit(rows[i]),
                            onDelete: () => onDelete(rows[i]),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: _ListFooter(
              total: total,
              page: page,
              pageCount: pageCount,
              onPage: onPage,
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileContributionCard extends StatelessWidget {
  const _MobileContributionCard({
    required this.index,
    required this.row,
    required this.languageLabel,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final Contribution row;
  final String languageLabel;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _LanguageBadge(languageLabel),
                      const SizedBox(height: 8),
                      Text(
                        row.sourceText,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        row.targetText,
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 118),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _StatusBadge(status: row.status),
                      const SizedBox(height: 6),
                      Text(
                        _formatDate(row.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                      _RowMenu(
                        canEdit: row.status == 'pending',
                        onDetail: onOpen,
                        onEdit: onEdit,
                        onDelete: onDelete,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RowMenu extends StatelessWidget {
  const _RowMenu({
    required this.canEdit,
    required this.onDetail,
    required this.onEdit,
    required this.onDelete,
  });

  final bool canEdit;
  final VoidCallback onDetail;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Tùy chọn',
      onSelected: (value) {
        switch (value) {
          case 'detail':
            onDetail();
          case 'edit':
            onEdit();
          case 'delete':
            onDelete();
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'detail', child: Text('Xem chi tiết')),
        if (canEdit) const PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
        if (canEdit)
          const PopupMenuItem(
            value: 'delete',
            child: Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
      ],
      child: const Padding(
        padding: EdgeInsets.all(4),
        child: Icon(Icons.more_vert_rounded, size: 18),
      ),
    );
  }
}

class _LanguageBadge extends StatelessWidget {
  const _LanguageBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final short = label.replaceFirst(RegExp(r'^Tiếng\s+', caseSensitive: false), '');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.35)),
        color: AppTheme.primaryColor.withValues(alpha: 0.06),
      ),
      child: Text(
        short,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppTheme.primaryColor,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'approved' => ('Đã duyệt', AppTheme.accentJade),
      'rejected' => ('Từ chối', const Color(0xFF8B261E)),
      _ => ('Chờ duyệt', AppTheme.accentAmber),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({
    required this.total,
    required this.page,
    required this.pageCount,
    required this.onPage,
  });

  final int total;
  final int page;
  final int pageCount;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Tổng cộng: $total câu',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          onPressed: page > 0 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left_rounded, size: 22),
        ),
        for (var i = 0; i < pageCount && i < 5; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: InkWell(
              onTap: () => onPage(i),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: page == i ? AppTheme.primaryColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: page == i ? Colors.white : null,
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          onPressed: page < pageCount - 1 ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right_rounded, size: 22),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.signedIn, required this.onAdd});

  final bool signedIn;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              signedIn
                  ? 'Chưa có câu nào trong bộ lọc này.'
                  : 'Chưa có câu trên máy. Đăng nhập để đồng bộ lịch sử.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Đóng góp mới'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  const _DetailBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 14.5, height: 1.4)),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.profile,
    this.avatarUrl,
    this.uploadingAvatar = false,
    this.onChangeAvatar,
    required this.settings,
    required this.desktop,
    required this.onLogin,
    required this.onRegister,
    required this.onAdmin,
    required this.onOpenSettings,
    required this.onLogout,
    required this.onSync,
    required this.onThemeChanged,
    required this.onLocaleChanged,
    required this.syncing,
  });

  final SessionProfile profile;
  final String? avatarUrl;
  final bool uploadingAvatar;
  final VoidCallback? onChangeAvatar;
  final SettingsState settings;
  final bool desktop;
  final VoidCallback onLogin;
  final VoidCallback onRegister;
  final VoidCallback? onAdmin;
  final VoidCallback onOpenSettings;
  final VoidCallback? onLogout;
  final VoidCallback? onSync;
  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<Locale> onLocaleChanged;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = theme.dividerColor.withValues(alpha: 0.35);
    final surfaceColor = theme.cardTheme.color ?? theme.colorScheme.surface;

    final profileCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Tooltip(
                message: onChangeAvatar != null ? 'Đổi ảnh đại diện' : '',
                child: InkWell(
                  onTap: uploadingAvatar ? null : onChangeAvatar,
                  borderRadius: BorderRadius.circular(32),
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
                        backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl!) : null,
                        child: uploadingAvatar
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : (avatarUrl != null
                                  ? null
                                  : Text(
                                      profile.isSignedIn ? profile.initials : '?',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: theme.colorScheme.primary,
                                      ),
                                    )),
                      ),
                      if (onChangeAvatar != null)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: surfaceColor, width: 1.5),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              size: 11,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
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
                        Flexible(
                          child: Text(
                            profile.label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            profile.isSignedIn ? profile.roleLabel : 'Khách',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      profile.isSignedIn
                          ? (profile.email ?? 'Thành viên · gửi câu đã đối chiếu để rà soát')
                          : 'Đăng nhập để gửi câu đóng góp, đồng bộ học liệu & theo dõi tiến độ.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!profile.isSignedIn) ...[
                FilledButton.icon(
                  onPressed: onLogin,
                  icon: const Icon(Icons.login, size: 16),
                  label: const Text('Đăng nhập'),
                ),
                OutlinedButton.icon(
                  onPressed: onRegister,
                  icon: const Icon(Icons.person_add, size: 16),
                  label: const Text('Đăng ký'),
                ),
              ] else ...[
                FilledButton.tonalIcon(
                  onPressed: syncing ? null : onSync,
                  icon: syncing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync, size: 16),
                  label: Text(syncing ? 'Đang đồng bộ…' : 'Đồng bộ'),
                ),
                if (onAdmin != null)
                  OutlinedButton.icon(
                    onPressed: onAdmin,
                    icon: const Icon(Icons.admin_panel_settings, size: 16),
                    label: const Text('Quản trị'),
                  ),
                if (onLogout != null)
                  OutlinedButton.icon(
                    onPressed: onLogout,
                    icon: const Icon(Icons.logout, size: 16),
                    label: const Text('Đăng xuất'),
                  ),
              ],
            ],
          ),
        ],
      ),
    );

    final settingsCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.settings, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Cài đặt ứng dụng',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
              ),
              TextButton(
                onPressed: onOpenSettings,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Tất cả →'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Giao diện:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              for (final item in const [
                (ThemeMode.light, 'Sáng'),
                (ThemeMode.dark, 'Tối'),
                (ThemeMode.system, 'Hệ thống'),
              ])
                ChoiceChip(
                  label: Text(item.$2, style: const TextStyle(fontSize: 12)),
                  selected: settings.themeMode == item.$1,
                  onSelected: (_) => onThemeChanged(item.$1),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Ngôn ngữ:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              for (final item in const [('vi', 'Tiếng Việt'), ('en', 'English')])
                ChoiceChip(
                  label: Text(item.$2, style: const TextStyle(fontSize: 12)),
                  selected: settings.locale.languageCode == item.$1,
                  onSelected: (_) => onLocaleChanged(Locale(item.$1)),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ],
      ),
    );

    if (desktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 6, child: profileCard),
          const SizedBox(width: 14),
          Expanded(flex: 5, child: settingsCard),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        profileCard,
        const SizedBox(height: 12),
        settingsCard,
      ],
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({
    required this.isDark,
    required this.needs,
    required this.locale,
    required this.onContribute,
    required this.onPrimary,
  });

  final bool isDark;
  final List<ContributeLanguageNeed> needs;
  final String locale;
  final ValueChanged<String> onContribute;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final lead = needs.isEmpty ? null : needs.first;
    final title = lead == null
        ? 'Chung tay làm giàu kho câu đối chiếu'
        : 'Ưu tiên: ${locale == 'vi' ? lead.nameVi : lead.nameEn}';
    final subtitle = lead == null
        ? 'Đóng góp câu dân tộc ↔ tiếng Việt để cộng đồng kiểm chứng.'
        : 'Còn thiếu khoảng ${lead.remaining} câu đã duyệt (mục tiêu ${lead.targetCount}).';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF2C1613), Color(0xFF1B1B1F)]
              : const [Color(0xFF8B261E), Color(0xFF6B1D16)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'NGÔN NGỮ CẦN ĐÓNG GÓP',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFFD54F),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          if (lead != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: lead.progress,
                minHeight: 6,
                backgroundColor: Colors.white24,
                color: const Color(0xFFFFD54F),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${lead.phraseCount} / ${lead.targetCount} câu đã có trong học liệu',
              style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.7)),
            ),
          ],
          if (needs.length > 1) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in needs.skip(1).take(4))
                  Material(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      onTap: () => onContribute(item.languageCode),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          '${locale == 'vi' ? item.nameVi : item.nameEn} · ${item.phraseCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF8B261E),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () {
              if (lead != null) {
                onContribute(lead.languageCode);
              } else {
                onPrimary();
              }
            },
            icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
            label: const Text(
              'Đóng góp câu mới',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModalFieldLabel extends StatelessWidget {
  const _ModalFieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.82),
        ),
      ),
    );
  }
}
