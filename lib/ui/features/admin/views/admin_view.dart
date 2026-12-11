import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/services/api_client.dart';
import '../../../../domain/models/heritage_post.dart';
import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/app_feedback.dart';
import '../../../core/app_theme.dart';
import '../../heritage/widgets/heritage_post_card.dart';
import '../../settings/view_models/settings_view_model.dart';

class AdminView extends ConsumerStatefulWidget {
  const AdminView({super.key});

  @override
  ConsumerState<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends ConsumerState<AdminView> {
  static const _sectionOverview = 0;
  static const _sectionReview = 1;
  static const _sectionHeritage = 2;
  static const _sectionLessons = 3;

  int _sectionIndex = _sectionOverview;
  int _pendingCount = 0;
  Map<String, dynamic> _stats = const {};
  List<Contribution> _queue = const [];
  List<HeritagePost> _heritageQueue = const [];
  List<UserProfile> _users = const [];
  List<Map<String, dynamic>> _reports = const [];
  List<Map<String, dynamic>> _lessons = const [];
  String _queueStatus = 'pending';
  String _heritageStatus = 'pending';
  bool _loading = true;
  bool _queueBusy = false;
  bool _heritageBusy = false;
  String? _error;
  final Map<String, List<Contribution>> _queueByStatus = {};
  final Map<String, List<HeritagePost>> _heritageByStatus = {};
  int _queueFetchGen = 0;
  int _heritageFetchGen = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    final profile = ref.read(sessionProfileProvider);
    if (!profile.isStaff) {
      if (!mounted) return;
      setState(() => _loading = false);
      return;
    }
    await _reload();
  }

  void _goToSection(
    int index, {
    String? contributionStatus,
    String? heritageStatus,
  }) {
    setState(() => _sectionIndex = index);
    if (contributionStatus != null) {
      _setContributionStatus(contributionStatus);
    }
    if (heritageStatus != null) {
      _setHeritageStatus(heritageStatus);
    }
  }

  void _applyStats(Map<String, dynamic> stats) {
    final byStatus = Map<String, dynamic>.from(stats['contributions_by_status'] as Map? ?? {});
    final heritageByStatus = Map<String, dynamic>.from(
      stats['heritage_posts_by_status'] as Map? ?? {},
    );
    _stats = stats;
    _pendingCount =
        ((byStatus['pending'] as num?)?.toInt() ?? 0) +
        ((heritageByStatus['pending'] as num?)?.toInt() ?? 0);
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = ref.read(apiClientProvider);
    final profile = ref.read(sessionProfileProvider);
    try {
      final results = await Future.wait<Object>([
        api.guard(api.adminStats()),
        api.guard(api.reviewQueue(status: _queueStatus)),
        api.guard(api.listHeritagePosts(status: _heritageStatus, limit: 50)),
        api.guard(api.adminLessons()),
        if (profile.isAdmin)
          api.guard(api.adminUsers())
        else
          Future<List<UserProfile>>.value(const []),
        if (profile.isAdmin)
          api.guard(api.adminReports())
        else
          Future<List<Map<String, dynamic>>>.value(const []),
      ]);
      if (!mounted) return;
      final stats = results[0] as Map<String, dynamic>;
      final queue = results[1] as List<Contribution>;
      final heritageQueue = results[2] as List<HeritagePost>;
      final lessons = results[3] as List<Map<String, dynamic>>;
      final users = results[4] as List<UserProfile>;
      final reports = results[5] as List<Map<String, dynamic>>;
      _queueByStatus[_queueStatus] = queue;
      _heritageByStatus[_heritageStatus] = heritageQueue;
      setState(() {
        _applyStats(stats);
        _queue = queue;
        _heritageQueue = heritageQueue;
        _lessons = lessons;
        _users = users;
        _reports = reports;
        _queueBusy = false;
        _heritageBusy = false;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _refreshStats() async {
    try {
      final stats = await ref.read(apiClientProvider).guard(
            ref.read(apiClientProvider).adminStats(),
          );
      if (!mounted) return;
      setState(() => _applyStats(stats));
    } catch (_) {
      // Keep previous counts on soft refresh failure.
    }
  }

  Future<void> _setContributionStatus(String status) async {
    if (status == _queueStatus) return;
    final cached = _queueByStatus[status];
    setState(() {
      _queueStatus = status;
      if (cached != null) {
        _queue = cached;
        _queueBusy = false;
      } else {
        _queueBusy = true;
      }
    });
    if (cached != null) return;
    await _fetchContributionQueue(status);
  }

  Future<void> _fetchContributionQueue(String status, {bool force = false}) async {
    if (!force && _queueByStatus.containsKey(status)) {
      if (!mounted) return;
      if (_queueStatus == status) {
        setState(() {
          _queue = _queueByStatus[status]!;
          _queueBusy = false;
        });
      }
      return;
    }
    final gen = ++_queueFetchGen;
    if (mounted && _queueStatus == status) {
      setState(() => _queueBusy = true);
    }
    try {
      final queue = await ref.read(apiClientProvider).guard(
            ref.read(apiClientProvider).reviewQueue(status: status),
          );
      _queueByStatus[status] = queue;
      if (!mounted || gen != _queueFetchGen) return;
      if (_queueStatus == status) {
        setState(() {
          _queue = queue;
          _queueBusy = false;
        });
      }
    } catch (error) {
      if (!mounted || gen != _queueFetchGen) return;
      if (_queueStatus == status) {
        setState(() => _queueBusy = false);
        showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
      }
    }
  }

  Future<void> _setHeritageStatus(String status) async {
    if (status == _heritageStatus) return;
    final cached = _heritageByStatus[status];
    setState(() {
      _heritageStatus = status;
      if (cached != null) {
        _heritageQueue = cached;
        _heritageBusy = false;
      } else {
        _heritageBusy = true;
      }
    });
    if (cached != null) return;
    await _fetchHeritageQueue(status);
  }

  Future<void> _fetchHeritageQueue(String status, {bool force = false}) async {
    if (!force && _heritageByStatus.containsKey(status)) {
      if (!mounted) return;
      if (_heritageStatus == status) {
        setState(() {
          _heritageQueue = _heritageByStatus[status]!;
          _heritageBusy = false;
        });
      }
      return;
    }
    final gen = ++_heritageFetchGen;
    if (mounted && _heritageStatus == status) {
      setState(() => _heritageBusy = true);
    }
    try {
      final queue = await ref.read(apiClientProvider).guard(
            ref.read(apiClientProvider).listHeritagePosts(status: status, limit: 50),
          );
      _heritageByStatus[status] = queue;
      if (!mounted || gen != _heritageFetchGen) return;
      if (_heritageStatus == status) {
        setState(() {
          _heritageQueue = queue;
          _heritageBusy = false;
        });
      }
    } catch (error) {
      if (!mounted || gen != _heritageFetchGen) return;
      if (_heritageStatus == status) {
        setState(() => _heritageBusy = false);
        showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
      }
    }
  }

  Future<void> _refreshAfterContributionChange() async {
    _queueByStatus.clear();
    await Future.wait([
      _fetchContributionQueue(_queueStatus, force: true),
      _refreshStats(),
    ]);
  }

  Future<void> _refreshAfterHeritageChange() async {
    _heritageByStatus.clear();
    await Future.wait([
      _fetchHeritageQueue(_heritageStatus, force: true),
      _refreshStats(),
    ]);
  }

  Future<void> _cycleTheme() async {
    final current = ref.read(settingsViewModelProvider).themeMode;
    final next = switch (current) {
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
      ThemeMode.system => ThemeMode.light,
    };
    await ref.read(settingsViewModelProvider.notifier).setTheme(next);
  }

  Future<void> _bulkApprove(List<Contribution> rows) async {
    final pending = rows.where((row) => row.status == 'pending' && row.id != null).toList();
    if (pending.isEmpty) {
      showAppSnack(context, 'Không có câu chờ duyệt để duyệt hàng loạt.', tone: AppFeedbackTone.warning);
      return;
    }
    final ok = await showAppConfirm(
      context,
      title: 'Duyệt hàng loạt?',
      message: 'Duyệt ${pending.length} câu đang chờ?',
      confirmLabel: 'Duyệt tất cả',
      cancelLabel: 'Huỷ',
    );
    if (!ok || !mounted) return;
    final api = ref.read(apiClientProvider);
    var success = 0;
    for (final row in pending) {
      try {
        await api.guard(
          api.reviewContribution(id: row.id!, status: 'approved'),
        );
        success += 1;
      } catch (_) {
        // Continue remaining items; summary snack below.
      }
    }
    if (!mounted) return;
    showAppSnack(
      context,
      'Đã duyệt $success/${pending.length} câu.',
      tone: success == pending.length ? AppFeedbackTone.success : AppFeedbackTone.warning,
    );
    await _refreshAfterContributionChange();
  }

  Future<void> _review(Contribution row, String status) async {
    final noteController = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) {
          final approve = status == 'approved';
          final scheme = Theme.of(context).colorScheme;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Text(approve ? 'Duyệt câu này?' : 'Từ chối câu này?'),
            content: TextField(
              controller: noteController,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Ghi chú rà soát (tuỳ chọn)'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
              FilledButton(
                style: approve
                    ? null
                    : FilledButton.styleFrom(backgroundColor: scheme.error),
                onPressed: () => Navigator.pop(context, true),
                child: Text(approve ? 'Duyệt' : 'Từ chối'),
              ),
            ],
          );
        },
      );
      if (ok != true || row.id == null) return;
      final api = ref.read(apiClientProvider);
      try {
        await api.guard(
          api.reviewContribution(
            id: row.id!,
            status: status,
            reviewNote: noteController.text,
          ),
        );
        if (!mounted) return;
        showAppSnack(
          context,
          status == 'approved' ? 'Đã duyệt câu.' : 'Đã từ chối câu.',
          tone: AppFeedbackTone.success,
        );
        await _refreshAfterContributionChange();
      } catch (error) {
        if (!mounted) return;
        showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
      }
    } finally {
      noteController.dispose();
    }
  }

  Future<void> _reviewHeritage(HeritagePost post, String status) async {
    final noteController = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) {
          final approve = status == 'approved';
          final scheme = Theme.of(context).colorScheme;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Text(approve ? 'Duyệt bài di sản này?' : 'Từ chối bài di sản?'),
            content: TextField(
              controller: noteController,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Ghi chú rà soát (tuỳ chọn)'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
              FilledButton(
                style: approve
                    ? null
                    : FilledButton.styleFrom(backgroundColor: scheme.error),
                onPressed: () => Navigator.pop(context, true),
                child: Text(approve ? 'Duyệt bài' : 'Từ chối'),
              ),
            ],
          );
        },
      );
      if (ok != true) return;
      final api = ref.read(apiClientProvider);
      try {
        await api.guard(
          api.reviewHeritagePost(
            postId: post.id,
            status: status,
            reviewNote: noteController.text,
          ),
        );
        if (!mounted) return;
        showAppSnack(
          context,
          status == 'approved'
              ? 'Đã duyệt bài lên Kênh Di Sản & cập nhật @ngonsacviet.'
              : 'Đã từ chối và gỡ bài khỏi @ngonsacviet.',
          tone: AppFeedbackTone.success,
        );
        await _refreshAfterHeritageChange();
      } catch (error) {
        if (!mounted) return;
        showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
      }
    } finally {
      noteController.dispose();
    }
  }

  Future<void> _changeRole(UserProfile user) async {
    final me = ref.read(sessionProfileProvider);
    if (me.id != null && me.id == user.id) {
      showAppSnack(context, 'Không thể đổi vai trò của chính mình.', tone: AppFeedbackTone.warning);
      return;
    }
    final next = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(
                  user.displayName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              for (final role in const ['member', 'reviewer', 'admin'])
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: Icon(_roleIcon(role), color: _brand(context)),
                  title: Text(_roleLabel(role)),
                  subtitle: Text(_roleHint(role)),
                  trailing: user.role == role
                      ? Icon(Icons.check_circle, color: AppTheme.accentJade)
                      : null,
                  onTap: () => Navigator.pop(context, role),
                ),
            ],
          ),
        ),
      ),
    );
    if (next == null || next == user.role) return;
    final api = ref.read(apiClientProvider);
    try {
      await api.guard(api.setUserRole(user.id, next));
      if (!mounted) return;
      showAppSnack(context, 'Đã cập nhật vai trò.', tone: AppFeedbackTone.success);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  Future<void> _createUser() async {
    final created = await _showUserForm();
    if (created == null || !mounted) return;
    final api = ref.read(apiClientProvider);
    try {
      await api.guard(
        api.createAdminUser(
          email: created.email,
          password: created.password!,
          displayName: created.displayName,
          role: created.role,
        ),
      );
      if (!mounted) return;
      showAppSnack(context, 'Đã thêm người dùng.', tone: AppFeedbackTone.success);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  Future<void> _editUser(UserProfile user) async {
    final edited = await _showUserForm(existing: user);
    if (edited == null || !mounted) return;
    final api = ref.read(apiClientProvider);
    try {
      await api.guard(
        api.updateAdminUser(
          user.id,
          email: edited.email,
          displayName: edited.displayName,
          role: edited.role,
          password: edited.password,
        ),
      );
      if (!mounted) return;
      showAppSnack(context, 'Đã cập nhật người dùng.', tone: AppFeedbackTone.success);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  Future<void> _deleteUser(UserProfile user) async {
    final me = ref.read(sessionProfileProvider);
    if (me.id == user.id) {
      showAppSnack(context, 'Không thể xoá tài khoản đang đăng nhập.', tone: AppFeedbackTone.warning);
      return;
    }
    final ok = await showAppConfirm(
      context,
      title: 'Xoá người dùng?',
      message: 'Xoá ${user.displayName} (${user.email})? Không thể hoàn tác.',
      confirmLabel: 'Xoá',
      cancelLabel: 'Huỷ',
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(apiClientProvider).guard(
            ref.read(apiClientProvider).deleteAdminUser(user.id),
          );
      if (!mounted) return;
      showAppSnack(context, 'Đã xoá người dùng.', tone: AppFeedbackTone.success);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  Future<_UserFormResult?> _showUserForm({UserProfile? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.displayName ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final passCtrl = TextEditingController();
    var role = existing?.role ?? 'member';
    try {
      return await showDialog<_UserFormResult>(
        context: context,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialog) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                title: Text(existing == null ? 'Thêm người dùng' : 'Sửa người dùng'),
                content: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(labelText: 'Tên hiển thị'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: emailCtrl,
                          decoration: const InputDecoration(labelText: 'Email'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: passCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: existing == null ? 'Mật khẩu' : 'Mật khẩu mới (tuỳ chọn)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: role,
                          decoration: const InputDecoration(labelText: 'Vai trò'),
                          items: const [
                            DropdownMenuItem(value: 'member', child: Text('Thành viên')),
                            DropdownMenuItem(value: 'reviewer', child: Text('Rà soát')),
                            DropdownMenuItem(value: 'admin', child: Text('Admin')),
                          ],
                          onChanged: (value) {
                            if (value != null) setDialog(() => role = value);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Huỷ')),
                  FilledButton(
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      final email = emailCtrl.text.trim();
                      final password = passCtrl.text;
                      if (name.isEmpty || email.isEmpty) return;
                      if (existing == null && password.length < 8) return;
                      Navigator.pop(
                        context,
                        _UserFormResult(
                          displayName: name,
                          email: email,
                          role: role,
                          password: password.isEmpty ? null : password,
                        ),
                      );
                    },
                    child: Text(existing == null ? 'Thêm' : 'Lưu'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      nameCtrl.dispose();
      emailCtrl.dispose();
      passCtrl.dispose();
    }
  }

  Future<void> _createReport() async {
    final reasonCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    String targetType = 'user';
    UserProfile? targetUser = _users.isEmpty ? null : _users.first;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialog) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                title: const Text('Thêm báo cáo vi phạm'),
                content: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: targetType,
                          decoration: const InputDecoration(labelText: 'Loại đối tượng'),
                          items: const [
                            DropdownMenuItem(value: 'user', child: Text('Người dùng')),
                            DropdownMenuItem(value: 'contribution', child: Text('Đóng góp câu')),
                            DropdownMenuItem(value: 'heritage_post', child: Text('Bài di sản')),
                            DropdownMenuItem(value: 'other', child: Text('Khác')),
                          ],
                          onChanged: (value) {
                            if (value != null) setDialog(() => targetType = value);
                          },
                        ),
                        if (targetType == 'user') ...[
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: targetUser?.id,
                            decoration: const InputDecoration(labelText: 'Người bị báo cáo'),
                            items: [
                              for (final row in _users)
                                DropdownMenuItem(value: row.id, child: Text('${row.displayName} · ${row.email}')),
                            ],
                            onChanged: (value) {
                              setDialog(() {
                                targetUser = _users.where((row) => row.id == value).firstOrNull;
                              });
                            },
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          controller: reasonCtrl,
                          decoration: const InputDecoration(labelText: 'Lý do'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: detailsCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(labelText: 'Chi tiết'),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Gửi báo cáo'),
                  ),
                ],
              );
            },
          );
        },
      );
      if (ok != true || reasonCtrl.text.trim().isEmpty) return;
      await ref.read(apiClientProvider).guard(
            ref.read(apiClientProvider).createAdminReport(
                  reason: reasonCtrl.text.trim(),
                  details: detailsCtrl.text.trim(),
                  targetType: targetType,
                  targetUserId: targetType == 'user' ? targetUser?.id : null,
                ),
          );
      if (!mounted) return;
      showAppSnack(context, 'Đã ghi nhận báo cáo.', tone: AppFeedbackTone.success);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    } finally {
      reasonCtrl.dispose();
      detailsCtrl.dispose();
    }
  }

  Future<void> _updateReport(Map<String, dynamic> report, String status) async {
    try {
      await ref.read(apiClientProvider).guard(
            ref.read(apiClientProvider).updateAdminReport(
                  report['id'] as String,
                  status: status,
                ),
          );
      if (!mounted) return;
      showAppSnack(context, 'Đã cập nhật báo cáo.', tone: AppFeedbackTone.success);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  Future<void> _openLessonEditor(Map<String, dynamic> summary) async {
    final api = ref.read(apiClientProvider);
    try {
      final detail = await api.guard(api.adminLesson(summary['id'] as String));
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) => _LessonEditorSheet(
          lesson: detail,
          onChanged: _reload,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProfileProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isAdmin = profile.isAdmin;
    final themeMode = ref.watch(settingsViewModelProvider).themeMode;

    if (!profile.isStaff) {
      return Scaffold(
        backgroundColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Quản trị'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.canPop() ? context.pop() : context.go('/translate'),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: _SurfaceCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.admin_panel_settings_rounded,
                        size: 34,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Khu vực dành cho người rà soát',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Đăng nhập bằng tài khoản được cấp quyền để duyệt câu, bài di sản và theo dõi hệ thống.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.go('/login?next=/admin'),
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Đăng nhập quản trị'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final sectionTitles = <String>[
      'Tổng quan',
      'Duyệt câu',
      'Duyệt di sản',
      'Bài học',
      if (isAdmin) 'Người dùng',
    ];
    final safeIndex = _sectionIndex.clamp(0, sectionTitles.length - 1);
    if (safeIndex != _sectionIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _sectionIndex = safeIndex);
      });
    }

    Widget sidebar({required bool inDrawer}) => _AdminSidebar(
          profile: profile,
          selectedIndex: safeIndex,
          isAdmin: isAdmin,
          pendingCount: _pendingCount,
          onBack: () {
            if (inDrawer) Navigator.of(context).maybePop();
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/translate');
            }
          },
          onSelect: (index) {
            if (inDrawer) Navigator.of(context).maybePop();
            _goToSection(index);
          },
        );

    Widget bodyContent() {
      if (_loading) return const Center(child: CircularProgressIndicator());
      if (_error != null) return _ErrorPane(message: _error!, onRetry: _reload);
      return IndexedStack(
        index: safeIndex,
        children: [
          _OverviewPane(
            stats: _stats,
            onOpenPendingContributions: () =>
                _goToSection(_sectionReview, contributionStatus: 'pending'),
            onOpenApprovedContributions: () =>
                _goToSection(_sectionReview, contributionStatus: 'approved'),
            onOpenPendingHeritage: () =>
                _goToSection(_sectionHeritage, heritageStatus: 'pending'),
            onOpenVerifiedPhrases: () => _goToSection(_sectionLessons),
          ),
          _ReviewPane(
            queue: _queue,
            status: _queueStatus,
            busy: _queueBusy,
            statusCounts: Map<String, dynamic>.from(
              _stats['contributions_by_status'] as Map? ?? {},
            ),
            onStatus: _setContributionStatus,
            onApprove: (row) => _review(row, 'approved'),
            onReject: (row) => _review(row, 'rejected'),
            onBulkApprove: _bulkApprove,
          ),
          _HeritageReviewPane(
            queue: _heritageQueue,
            status: _heritageStatus,
            busy: _heritageBusy,
            statusCounts: Map<String, dynamic>.from(
              _stats['heritage_posts_by_status'] as Map? ?? {},
            ),
            resolveUrl: ref.read(apiClientProvider).resolveUrl,
            onTranslate: (postId, targetLang) => ref.read(apiClientProvider).guard(
                  ref.read(apiClientProvider).translateHeritagePost(
                        postId: postId,
                        targetLang: targetLang,
                      ),
                ),
            onStatus: _setHeritageStatus,
            onApprove: (post) => _reviewHeritage(post, 'approved'),
            onReject: (post) => _reviewHeritage(post, 'rejected'),
          ),
          _LessonsPane(lessons: _lessons, onOpen: _openLessonEditor),
          if (isAdmin)
            _UsersPane(
              users: _users,
              reports: _reports,
              roleCounts: Map<String, dynamic>.from(_stats['users_by_role'] as Map? ?? {}),
              onChangeRole: _changeRole,
              onCreateUser: _createUser,
              onEditUser: _editUser,
              onDeleteUser: _deleteUser,
              onCreateReport: _createReport,
              onUpdateReport: _updateReport,
            ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
      drawer: wide ? null : Drawer(child: sidebar(inDrawer: true)),
      body: SafeArea(
        child: Row(
          children: [
            if (wide) ...[
              SizedBox(
                width: 248,
                child: sidebar(inDrawer: false),
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: theme.dividerColor.withValues(alpha: 0.35),
              ),
            ],
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: _AdminTopBar(
                      title: sectionTitles[safeIndex],
                      profile: profile,
                      pendingCount: _pendingCount,
                      loading: _loading,
                      themeMode: themeMode,
                      showMenu: !wide,
                      onReload: _reload,
                      onCycleTheme: _cycleTheme,
                      dateRangeLabel: safeIndex == _sectionOverview
                          ? _overviewDateRangeLabel(_stats)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: bodyContent(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _brand(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? AppTheme.primaryDarkColor : AppTheme.primaryColor;

String _overviewDateRangeLabel(Map<String, dynamic> stats) {
  final rows = List<Map<String, dynamic>>.from(
    (stats['contributions_timeline'] as List?) ?? const [],
  );
  if (rows.length < 2) return '14 ngày gần nhất';
  String fmt(String iso) {
    final parts = iso.split('-');
    if (parts.length < 3) return iso;
    return '${int.tryParse(parts[2]) ?? parts[2]} thg ${int.tryParse(parts[1]) ?? parts[1]}';
  }

  final start = '${rows.first['date'] ?? ''}';
  final end = '${rows.last['date'] ?? ''}';
  return '14 ngày gần nhất (${fmt(start)} - ${fmt(end)})';
}

int _timelineDayCount(List<Map<String, dynamic>> rows, int index) =>
    index >= 0 && index < rows.length ? ((rows[index]['count'] as num?)?.toInt() ?? 0) : 0;

String? _weekOverWeekBadge(List<Map<String, dynamic>> rows) {
  if (rows.length < 14) return null;
  final recent = List.generate(7, (i) => _timelineDayCount(rows, rows.length - 7 + i))
      .fold<int>(0, (a, b) => a + b);
  final prior = List.generate(7, (i) => _timelineDayCount(rows, rows.length - 14 + i))
      .fold<int>(0, (a, b) => a + b);
  if (prior <= 0) return recent > 0 ? '+100%' : null;
  final pct = (((recent - prior) / prior) * 100).round();
  if (pct == 0) return null;
  return pct > 0 ? '+$pct%' : '$pct%';
}

IconData _themeIcon(ThemeMode mode) => switch (mode) {
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.dark => Icons.dark_mode_rounded,
      ThemeMode.system => Icons.brightness_auto_rounded,
    };

String _themeTooltip(ThemeMode mode) => switch (mode) {
      ThemeMode.light => 'Đang sáng — chạm để tối',
      ThemeMode.dark => 'Đang tối — chạm theo hệ thống',
      ThemeMode.system => 'Theo hệ thống — chạm để sáng',
    };

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.profile,
    required this.selectedIndex,
    required this.isAdmin,
    required this.pendingCount,
    required this.onBack,
    required this.onSelect,
  });

  final SessionProfile profile;
  final int selectedIndex;
  final bool isAdmin;
  final int pendingCount;
  final VoidCallback onBack;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = <(int, String, IconData)>[
      (0, 'Tổng quan', Icons.dashboard_outlined),
      (1, 'Duyệt câu', Icons.rate_review_outlined),
      (2, 'Duyệt di sản', Icons.dynamic_feed_outlined),
      (3, 'Bài học', Icons.menu_book_outlined),
      if (isAdmin) (4, 'Người dùng', Icons.group_outlined),
    ];

    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  child: Row(
                    children: [
                      Icon(Icons.arrow_back_rounded, color: theme.colorScheme.onSurface),
                      const SizedBox(width: 10),
                      Text(
                        'Quản trị',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                '${profile.label} · ${profile.roleLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ),
            if (pendingCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.accentAmber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$pendingCount chờ duyệt',
                    style: const TextStyle(
                      color: Color(0xFF9A6B16),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            const Divider(height: 1),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                child: Material(
                  color: selectedIndex == item.$1
                      ? AppTheme.primaryColor.withValues(alpha: 0.10)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => onSelect(item.$1),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: selectedIndex == item.$1
                            ? const Border(
                                left: BorderSide(color: AppTheme.primaryColor, width: 3),
                              )
                            : null,
                      ),
                      padding: EdgeInsets.fromLTRB(
                        selectedIndex == item.$1 ? 9 : 12,
                        12,
                        12,
                        12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            item.$3,
                            size: 20,
                            color: selectedIndex == item.$1
                                ? AppTheme.primaryColor
                                : theme.colorScheme.onSurface.withValues(alpha: 0.65),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.$2,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: selectedIndex == item.$1
                                    ? AppTheme.primaryColor
                                    : theme.colorScheme.onSurface.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AdminTopBar extends StatelessWidget {
  const _AdminTopBar({
    required this.title,
    required this.profile,
    required this.pendingCount,
    required this.loading,
    required this.themeMode,
    required this.showMenu,
    required this.onReload,
    required this.onCycleTheme,
    this.dateRangeLabel,
  });

  final String title;
  final SessionProfile profile;
  final int pendingCount;
  final bool loading;
  final ThemeMode themeMode;
  final bool showMenu;
  final VoidCallback onReload;
  final VoidCallback onCycleTheme;
  final String? dateRangeLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _SurfaceCard(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Row(
        children: [
          if (showMenu)
            IconButton(
              onPressed: () => Scaffold.of(context).openDrawer(),
              icon: const Icon(Icons.menu_rounded),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (showMenu) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${profile.label} · ${profile.roleLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (dateRangeLabel != null) ...[
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: theme.dividerColor.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    dateRangeLabel!,
                    style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                  ),
                ],
              ),
            ),
          ],
          if (pendingCount > 0 && showMenu)
            Container(
              margin: const EdgeInsets.only(right: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.accentAmber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$pendingCount',
                style: const TextStyle(
                  color: Color(0xFF9A6B16),
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          IconButton(
            tooltip: _themeTooltip(themeMode),
            onPressed: onCycleTheme,
            icon: Icon(_themeIcon(themeMode)),
          ),
          IconButton(
            tooltip: 'Tải lại',
            onPressed: loading ? null : onReload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppTheme.darkCardBorder : AppTheme.lightCardBorder,
        ),
      ),
      padding: padding,
      child: child,
    );
  }
}

class _ErrorPane extends StatelessWidget {
  const _ErrorPane({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: _SurfaceCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 40, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Thử lại')),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewPane extends StatelessWidget {
  const _OverviewPane({
    required this.stats,
    required this.onOpenPendingContributions,
    required this.onOpenApprovedContributions,
    required this.onOpenPendingHeritage,
    required this.onOpenVerifiedPhrases,
  });

  final Map<String, dynamic> stats;
  final VoidCallback onOpenPendingContributions;
  final VoidCallback onOpenApprovedContributions;
  final VoidCallback onOpenPendingHeritage;
  final VoidCallback onOpenVerifiedPhrases;

  int _n(String key) => (stats[key] as num?)?.toInt() ?? 0;

  Map<String, dynamic> _map(String key) => Map<String, dynamic>.from(stats[key] as Map? ?? {});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byStatus = _map('contributions_by_status');
    final heritageByStatus = _map('heritage_posts_by_status');
    final timeline = List<Map<String, dynamic>>.from(
      (stats['contributions_timeline'] as List?) ?? const [],
    );
    final languages = List<Map<String, dynamic>>.from(
      (stats['contributions_by_language'] as List?) ?? const [],
    );
    final pending = (byStatus['pending'] as num?)?.toInt() ?? 0;
    final approved = (byStatus['approved'] as num?)?.toInt() ?? 0;
    final heritagePending = (heritageByStatus['pending'] as num?)?.toInt() ?? 0;
    final todayCount = timeline.isEmpty ? 0 : _timelineDayCount(timeline, timeline.length - 1);
    final wow = _weekOverWeekBadge(timeline);
    final priority = <_PriorityItem>[
      _PriorityItem(
        label: 'Chờ duyệt câu',
        value: pending,
        icon: Icons.hourglass_top_rounded,
        accent: AppTheme.accentAmber,
        badge: wow,
        badgeTone: _BadgeTone.amber,
        onTap: onOpenPendingContributions,
      ),
      _PriorityItem(
        label: 'Câu đã duyệt',
        value: approved,
        icon: Icons.check_circle_outline,
        accent: AppTheme.accentJade,
        badge: todayCount > 0 ? '+$todayCount hôm nay' : null,
        badgeTone: _BadgeTone.jade,
        onTap: onOpenApprovedContributions,
      ),
      _PriorityItem(
        label: 'Di sản chờ duyệt',
        value: heritagePending,
        icon: Icons.layers_rounded,
        accent: AppTheme.primaryColor,
        badge: heritagePending > 0 ? 'Cần xử lý' : null,
        badgeTone: _BadgeTone.danger,
        onTap: onOpenPendingHeritage,
      ),
      _PriorityItem(
        label: 'Câu đã xác minh',
        value: _n('phrases_verified'),
        icon: Icons.verified_outlined,
        accent: const Color(0xFF3B82F6),
        onTap: onOpenVerifiedPhrases,
      ),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 900;

    Widget tile(_PriorityItem item) => _PriorityTile(item: item);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Text(
          'Ưu tiên hôm nay',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Chạm vào khối để mở đúng hàng chờ hoặc kho bài học.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(height: 12),
        if (wide)
          Row(
            children: [
              for (var i = 0; i < priority.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: tile(priority[i])),
              ],
            ],
          )
        else
          Column(
            children: [
              Row(
                children: [
                  Expanded(child: tile(priority[0])),
                  const SizedBox(width: 10),
                  Expanded(child: tile(priority[1])),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: tile(priority[2])),
                  const SizedBox(width: 10),
                  Expanded(child: tile(priority[3])),
                ],
              ),
            ],
          ),
        const SizedBox(height: 18),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _TimelineChartCard(rows: timeline)),
              const SizedBox(width: 12),
              Expanded(flex: 4, child: _LanguageChartCard(rows: languages)),
            ],
          )
        else ...[
          _TimelineChartCard(rows: timeline),
          const SizedBox(height: 12),
          _LanguageChartCard(rows: languages),
        ],
      ],
    );
  }
}

enum _BadgeTone { amber, jade, danger }

class _PriorityItem {
  const _PriorityItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.badge,
    this.badgeTone = _BadgeTone.amber,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color accent;
  final String? badge;
  final _BadgeTone badgeTone;
  final VoidCallback onTap;
}

class _PriorityTile extends StatelessWidget {
  const _PriorityTile({required this.item});

  final _PriorityItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final badgeColors = switch (item.badgeTone) {
      _BadgeTone.amber => (const Color(0xFFFFF4E0), const Color(0xFF9A6B16)),
      _BadgeTone.jade => (const Color(0xFFE6F5EE), const Color(0xFF1F6B4A)),
      _BadgeTone.danger => (const Color(0xFFFCE9E7), AppTheme.primaryColor),
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(16),
        child: _SurfaceCard(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(item.icon, color: item.accent, size: 18),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.28),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${item.value} ',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1.05,
                        ),
                      ),
                      TextSpan(
                        text: item.label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (item.badge != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColors.$1,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    item.badge!,
                    style: TextStyle(
                      color: badgeColors.$2,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewPane extends ConsumerStatefulWidget {
  const _ReviewPane({
    required this.queue,
    required this.status,
    required this.busy,
    required this.statusCounts,
    required this.onStatus,
    required this.onApprove,
    required this.onReject,
    required this.onBulkApprove,
  });

  final List<Contribution> queue;
  final String status;
  final bool busy;
  final Map<String, dynamic> statusCounts;
  final ValueChanged<String> onStatus;
  final ValueChanged<Contribution> onApprove;
  final ValueChanged<Contribution> onReject;
  final Future<void> Function(List<Contribution> rows) onBulkApprove;

  @override
  ConsumerState<_ReviewPane> createState() => _ReviewPaneState();
}

class _ReviewPaneState extends ConsumerState<_ReviewPane> {
  final _searchController = TextEditingController();
  String _query = '';
  final Set<String> _selectedIds = {};
  String? _focusedId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _ReviewPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status || oldWidget.queue != widget.queue) {
      _selectedIds.removeWhere(
        (id) => !widget.queue.any((row) => (row.id ?? row.clientId) == id),
      );
    }
  }

  int _count(String key) => (widget.statusCounts[key] as num?)?.toInt() ?? 0;

  List<Contribution> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.queue;
    return widget.queue.where((row) {
      final hay =
          '${row.sourceText} ${row.targetText} ${row.contributorName ?? ''} ${row.languageCode} ${row.note ?? ''}'
              .toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  void _toggleSelect(Contribution row) {
    final key = row.id ?? row.clientId;
    setState(() {
      if (_selectedIds.contains(key)) {
        _selectedIds.remove(key);
      } else {
        _selectedIds.add(key);
      }
      _focusedId = key;
    });
  }

  Future<void> _bulkApproveSelected() async {
    final rows = _filtered
        .where((row) => _selectedIds.contains(row.id ?? row.clientId))
        .toList();
    final target = rows.isEmpty ? _filtered : rows;
    await widget.onBulkApprove(target);
    if (mounted) setState(() => _selectedIds.clear());
  }

  void _showDetail(Contribution row, String languageLabel) {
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
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(languageLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Text(row.sourceText, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(row.targetText, style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.7))),
                const SizedBox(height: 12),
                Text('Người gửi: ${row.contributorName?.trim().isNotEmpty == true ? row.contributorName! : 'Ẩn danh'}'),
                Text('Thời gian: ${_formatReviewDate(row.createdAt)}'),
                if (row.note != null && row.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Nguồn: ${row.note}'),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final languages = ref.watch(languagesProvider).asData?.value ?? const <Language>[];
    final langName = {
      for (final lang in languages) lang.code: lang.nameVi,
    };
    final filtered = _filtered;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: wide
              ? Row(
                  children: [
                    Expanded(child: _buildSearchField()),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: widget.status == 'pending' ? _bulkApproveSelected : null,
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: const Text('Duyệt hàng loạt', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                )
              : Column(
                  children: [
                    _buildSearchField(),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: widget.status == 'pending' ? _bulkApproveSelected : null,
                        icon: const Icon(Icons.done_all_rounded, size: 18),
                        label: const Text('Duyệt hàng loạt', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
        ),
        _StatusSegmentBar(
          status: widget.status,
          counts: {
            'pending': _count('pending'),
            'approved': _count('approved'),
            'rejected': _count('rejected'),
          },
          onStatus: widget.onStatus,
        ),
        Expanded(
          child: Stack(
            children: [
              if (widget.busy && filtered.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (filtered.isEmpty)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inbox_outlined,
                        size: 44,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _query.isEmpty ? 'Không có câu trong mục này' : 'Không tìm thấy câu phù hợp',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final row = filtered[index];
                    final key = row.id ?? row.clientId;
                    final languageLabel = langName[row.languageCode] ?? row.languageCode;
                    return _ContributionCard(
                      index: index + 1,
                      row: row,
                      languageLabel: languageLabel,
                      selected: _selectedIds.contains(key),
                      focused: _focusedId == key,
                      onToggleSelect: () => _toggleSelect(row),
                      onApprove: () => widget.onApprove(row),
                      onReject: () => widget.onReject(row),
                      onDetail: () => _showDetail(row, languageLabel),
                    );
                  },
                ),
              if (widget.busy && filtered.isNotEmpty)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _query = value),
      decoration: InputDecoration(
        hintText: 'Tìm kiếm câu tiếng dân tộc, nghĩa tiếng Việt, người gửi...',
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

class _StatusSegmentBar extends StatelessWidget {
  const _StatusSegmentBar({
    required this.status,
    required this.onStatus,
    this.counts = const {},
  });

  final String status;
  final ValueChanged<String> onStatus;
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: _SurfaceCard(
        padding: const EdgeInsets.all(6),
        child: Row(
          children: [
            for (final item in const [
              ('pending', 'Chờ duyệt'),
              ('approved', 'Đã duyệt'),
              ('rejected', 'Từ chối'),
            ])
              Expanded(
                child: _FilterChip(
                  label: counts.containsKey(item.$1)
                      ? '${item.$2} (${counts[item.$1] ?? 0})'
                      : item.$2,
                  selected: status == item.$1,
                  onTap: () => onStatus(item.$1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeritageReviewPane extends StatelessWidget {
  const _HeritageReviewPane({
    required this.queue,
    required this.status,
    required this.busy,
    required this.statusCounts,
    required this.resolveUrl,
    required this.onTranslate,
    required this.onStatus,
    required this.onApprove,
    required this.onReject,
  });

  final List<HeritagePost> queue;
  final String status;
  final bool busy;
  final Map<String, dynamic> statusCounts;
  final String Function(String? path) resolveUrl;
  final Future<HeritagePostTranslation> Function(String postId, String targetLang) onTranslate;
  final ValueChanged<String> onStatus;
  final ValueChanged<HeritagePost> onApprove;
  final ValueChanged<HeritagePost> onReject;

  int _count(String key) => (statusCounts[key] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        _StatusSegmentBar(
          status: status,
          counts: {
            'pending': _count('pending'),
            'approved': _count('approved'),
            'rejected': _count('rejected'),
          },
          onStatus: onStatus,
        ),
        Expanded(
          child: Stack(
            children: [
              if (busy && queue.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (queue.isEmpty)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.dynamic_feed_outlined,
                        size: 44,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Không có bài di sản trong mục này',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: queue.length,
                  itemBuilder: (context, index) {
                    final post = queue[index];
                    return HeritagePostCard(
                      post: post,
                      resolveUrl: resolveUrl,
                      peopleName: post.peopleSlug,
                      showStatus: true,
                      onTranslate: (targetLang) => onTranslate(post.id, targetLang),
                      footerExtra: status == 'pending'
                          ? Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => onReject(post),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: theme.colorScheme.error,
                                      side: BorderSide(
                                        color: theme.colorScheme.error.withValues(alpha: 0.35),
                                      ),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: const Text('Từ chối'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => onApprove(post),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: const Text('Duyệt bài'),
                                  ),
                                ),
                              ],
                            )
                          : null,
                    );
                  },
                ),
              if (busy && queue.isNotEmpty)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
      color: selected ? AppTheme.primaryColor : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: selected
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ),
      ),
    );
  }
}

String _formatReviewDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '—';
  final dt = DateTime.tryParse(raw)?.toLocal();
  if (dt == null) return raw;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
}

class _ContributionCard extends StatelessWidget {
  const _ContributionCard({
    required this.index,
    required this.row,
    required this.languageLabel,
    required this.selected,
    required this.focused,
    required this.onToggleSelect,
    required this.onApprove,
    required this.onReject,
    required this.onDetail,
  });

  final int index;
  final Contribution row;
  final String languageLabel;
  final bool selected;
  final bool focused;
  final VoidCallback onToggleSelect;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pending = row.status == 'pending';
    final contributor =
        (row.contributorName != null && row.contributorName!.trim().isNotEmpty)
            ? row.contributorName!.trim()
            : 'Ẩn danh';
    final highlight = selected || focused;
    final statusStyle = switch (row.status) {
      'approved' => (
          'Đã duyệt',
          const Color(0xFFD9F2E4),
          AppTheme.accentJade,
        ),
      'rejected' => (
          'Từ chối',
          theme.colorScheme.error.withValues(alpha: 0.12),
          theme.colorScheme.error,
        ),
      _ => (
          'Chờ duyệt',
          const Color(0xFFF5E6C8),
          const Color(0xFF9A6B1F),
        ),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: pending ? onToggleSelect : onDetail,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          decoration: BoxDecoration(
            color: highlight
                ? AppTheme.primaryColor.withValues(alpha: 0.06)
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlight
                  ? AppTheme.primaryColor.withValues(alpha: 0.55)
                  : theme.dividerColor.withValues(alpha: 0.35),
            ),
          ),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _IndexBadge(index: index),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 5,
                      child: _SentenceBlock(
                        languageLabel: languageLabel,
                        sourceText: row.sourceText,
                        targetText: row.targetText,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 3,
                      child: _MetaBlock(
                        contributor: contributor,
                        datetime: _formatReviewDate(row.createdAt),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _StatusChip(
                      label: statusStyle.$1,
                      background: statusStyle.$2,
                      foreground: statusStyle.$3,
                    ),
                    const SizedBox(width: 10),
                    if (pending) ...[
                      OutlinedButton.icon(
                        onPressed: onReject,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                          side: BorderSide(color: theme.colorScheme.error.withValues(alpha: 0.4)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: const Text('Từ chối', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: onApprove,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: const Text('Duyệt', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ] else
                      OutlinedButton(
                        onPressed: onDetail,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Xem chi tiết', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    IconButton(
                      onPressed: onDetail,
                      icon: Icon(
                        Icons.more_vert_rounded,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _IndexBadge(index: index),
                        const Spacer(),
                        _StatusChip(
                          label: statusStyle.$1,
                          background: statusStyle.$2,
                          foreground: statusStyle.$3,
                        ),
                        IconButton(
                          onPressed: onDetail,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _SentenceBlock(
                      languageLabel: languageLabel,
                      sourceText: row.sourceText,
                      targetText: row.targetText,
                    ),
                    const SizedBox(height: 12),
                    _MetaBlock(
                      contributor: contributor,
                      datetime: _formatReviewDate(row.createdAt),
                    ),
                    const SizedBox(height: 12),
                    if (pending)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: onReject,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.colorScheme.error,
                                side: BorderSide(color: theme.colorScheme.error.withValues(alpha: 0.4)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.close_rounded, size: 16),
                              label: const Text('Từ chối', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: onApprove,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.primaryColor,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.check_rounded, size: 16),
                              label: const Text('Duyệt', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: onDetail,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Xem chi tiết', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _IndexBadge extends StatelessWidget {
  const _IndexBadge({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
        shape: BoxShape.circle,
      ),
      child: Text(
        '$index',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}

class _SentenceBlock extends StatelessWidget {
  const _SentenceBlock({
    required this.languageLabel,
    required this.sourceText,
    required this.targetText,
  });

  final String languageLabel;
  final String sourceText;
  final String targetText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            languageLabel,
            style: const TextStyle(
              color: AppTheme.primaryColor,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          sourceText,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          targetText,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontStyle: FontStyle.italic,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _MetaBlock extends StatelessWidget {
  const _MetaBlock({
    required this.contributor,
    required this.datetime,
  });

  final String contributor;
  final String datetime;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.person_outline_rounded, size: 16, color: muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                contributor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, color: muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 14, color: muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                datetime,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}


class _LessonsPane extends StatelessWidget {
  const _LessonsPane({required this.lessons, required this.onOpen});

  final List<Map<String, dynamic>> lessons;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (lessons.isEmpty) {
      return const Center(child: Text('Chưa có bài học.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: lessons.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final row = lessons[index];
        final verified = (row['phrase_verified'] as num?)?.toInt() ?? 0;
        final total = (row['phrase_total'] as num?)?.toInt() ?? 0;
        final questions = (row['question_total'] as num?)?.toInt() ?? 0;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onOpen(row),
            child: _SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _brand(context).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${row['language_code']}'.toUpperCase(),
                          style: TextStyle(
                            color: _brand(context),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${row['level']}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                      const Spacer(),
                      Icon(Icons.edit_outlined, size: 18, color: theme.colorScheme.outline),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${row['title_vi']}',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${row['summary_vi']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$verified/$total câu đã xác minh · $questions câu hỏi',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      fontWeight: FontWeight.w600,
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
}

class _LessonEditorSheet extends ConsumerStatefulWidget {
  const _LessonEditorSheet({required this.lesson, required this.onChanged});

  final Map<String, dynamic> lesson;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<_LessonEditorSheet> createState() => _LessonEditorSheetState();
}

class _LessonEditorSheetState extends ConsumerState<_LessonEditorSheet> {
  late final TextEditingController _titleVi;
  late final TextEditingController _titleEn;
  late final TextEditingController _summaryVi;
  late final TextEditingController _summaryEn;
  late String _level;
  late List<Map<String, dynamic>> _phrases;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final lesson = widget.lesson;
    _titleVi = TextEditingController(text: '${lesson['title_vi'] ?? ''}');
    _titleEn = TextEditingController(text: '${lesson['title_en'] ?? ''}');
    _summaryVi = TextEditingController(text: '${lesson['summary_vi'] ?? ''}');
    _summaryEn = TextEditingController(text: '${lesson['summary_en'] ?? ''}');
    _level = '${lesson['level'] ?? 'basic'}';
    _phrases = (lesson['phrases'] as List? ?? const [])
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  @override
  void dispose() {
    _titleVi.dispose();
    _titleEn.dispose();
    _summaryVi.dispose();
    _summaryEn.dispose();
    super.dispose();
  }

  Future<void> _saveMeta() async {
    setState(() => _saving = true);
    final api = ref.read(apiClientProvider);
    try {
      final updated = await api.guard(
        api.updateAdminLesson(
          widget.lesson['id'] as String,
          titleVi: _titleVi.text.trim(),
          titleEn: _titleEn.text.trim(),
          summaryVi: _summaryVi.text.trim(),
          summaryEn: _summaryEn.text.trim(),
          level: _level,
        ),
      );
      if (!mounted) return;
      setState(() {
        _phrases = (updated['phrases'] as List? ?? const [])
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
        _saving = false;
      });
      showAppSnack(context, 'Đã lưu bài học.', tone: AppFeedbackTone.success);
      await widget.onChanged();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  Future<void> _addPhrase() async {
    final native = TextEditingController();
    final vi = TextEditingController();
    final en = TextEditingController();
    var verified = false;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialog) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: const Text('Thêm câu mẫu'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: native,
                    decoration: const InputDecoration(
                      labelText: 'Câu tiếng dân tộc (đã xác minh)',
                      helperText: 'Chỉ nhập câu đã được cộng đồng xác nhận.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: vi, decoration: const InputDecoration(labelText: 'Tiếng Việt')),
                  const SizedBox(height: 10),
                  TextField(controller: en, decoration: const InputDecoration(labelText: 'English')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đã xác minh'),
                    value: verified,
                    onChanged: (value) => setDialog(() => verified = value),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Thêm')),
            ],
          ),
        ),
      );
      if (ok != true) return;
      if (native.text.trim().isEmpty || vi.text.trim().isEmpty) {
        if (!mounted) return;
        showAppSnack(context, 'Cần đủ câu nguồn và tiếng Việt.', tone: AppFeedbackTone.warning);
        return;
      }
      final api = ref.read(apiClientProvider);
      final created = await api.guard(
        api.addAdminPhrase(
          widget.lesson['id'] as String,
          nativeText: native.text.trim(),
          viText: vi.text.trim(),
          enText: en.text.trim(),
          verified: verified,
        ),
      );
      if (!mounted) return;
      setState(() => _phrases = [..._phrases, created]);
      showAppSnack(context, 'Đã thêm câu mẫu.', tone: AppFeedbackTone.success);
      await widget.onChanged();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    } finally {
      native.dispose();
      vi.dispose();
      en.dispose();
    }
  }

  Future<void> _toggleVerified(Map<String, dynamic> phrase) async {
    final api = ref.read(apiClientProvider);
    try {
      final updated = await api.guard(
        api.updateAdminPhrase(
          phrase['id'] as String,
          verified: !(phrase['verified'] as bool? ?? false),
        ),
      );
      if (!mounted) return;
      setState(() {
        _phrases = [
          for (final row in _phrases)
            if (row['id'] == updated['id']) updated else row,
        ];
      });
      await widget.onChanged();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  Future<void> _deletePhrase(Map<String, dynamic> phrase) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Xoá câu mẫu?'),
        content: Text('${phrase['native_text']}\n${phrase['vi_text']}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final api = ref.read(apiClientProvider);
    try {
      await api.guard(api.deleteAdminPhrase(phrase['id'] as String));
      if (!mounted) return;
      setState(() => _phrases = _phrases.where((row) => row['id'] != phrase['id']).toList());
      showAppSnack(context, 'Đã xoá câu mẫu.', tone: AppFeedbackTone.success);
      await widget.onChanged();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sửa bài học',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              '${widget.lesson['language_code']}'.toUpperCase(),
              style: theme.textTheme.labelLarge?.copyWith(color: _brand(context)),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: [
                  TextField(controller: _titleVi, decoration: const InputDecoration(labelText: 'Tiêu đề (VI)')),
                  const SizedBox(height: 10),
                  TextField(controller: _titleEn, decoration: const InputDecoration(labelText: 'Title (EN)')),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _summaryVi,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Tóm tắt (VI)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _summaryEn,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Summary (EN)'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _level,
                    decoration: const InputDecoration(labelText: 'Cấp độ'),
                    items: const [
                      DropdownMenuItem(value: 'basic', child: Text('basic')),
                      DropdownMenuItem(value: 'intermediate', child: Text('intermediate')),
                      DropdownMenuItem(value: 'advanced', child: Text('advanced')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _level = value);
                    },
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _saving ? null : _saveMeta,
                    child: Text(_saving ? 'Đang lưu…' : 'Lưu metadata'),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Text(
                        'Câu mẫu (${_phrases.length})',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _addPhrase,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Thêm'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final phrase in _phrases)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SurfaceCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${phrase['native_text']}',
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text('${phrase['vi_text']}'),
                            if ('${phrase['en_text'] ?? ''}'.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${phrase['en_text']}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                FilterChip(
                                  selected: phrase['verified'] == true,
                                  label: Text(phrase['verified'] == true ? 'Đã xác minh' : 'Chưa xác minh'),
                                  onSelected: (_) => _toggleVerified(phrase),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: 'Xoá',
                                  onPressed: () => _deletePhrase(phrase),
                                  icon: const Icon(Icons.delete_outline_rounded),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserFormResult {
  const _UserFormResult({
    required this.displayName,
    required this.email,
    required this.role,
    this.password,
  });

  final String displayName;
  final String email;
  final String role;
  final String? password;
}

class _TimelineChartCard extends StatefulWidget {
  const _TimelineChartCard({required this.rows});

  final List<Map<String, dynamic>> rows;

  @override
  State<_TimelineChartCard> createState() => _TimelineChartCardState();
}

class _TimelineChartCardState extends State<_TimelineChartCard> {
  int? _activeIndex;

  @override
  void initState() {
    super.initState();
    _activeIndex = _defaultActiveIndex(widget.rows);
  }

  @override
  void didUpdateWidget(covariant _TimelineChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rows != widget.rows) {
      _activeIndex = _defaultActiveIndex(widget.rows);
    }
  }

  int? _defaultActiveIndex(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return null;
    var best = 0;
    var bestCount = -1;
    for (var i = 0; i < rows.length; i++) {
      final count = (rows[i]['count'] as num?)?.toInt() ?? 0;
      if (count >= bestCount) {
        bestCount = count;
        best = i;
      }
    }
    return bestCount > 0 ? best : null;
  }

  String _dayLabel(String iso) {
    final parts = iso.split('-');
    if (parts.length < 3) return iso;
    return '${parts[2]}/${parts[1]}';
  }

  String _axisLabel(String iso) {
    if (iso.length >= 10) return iso.substring(8, 10);
    return iso;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = widget.rows;
    final counts = [
      for (final row in rows) (row['count'] as num?)?.toInt() ?? 0,
    ];
    final total = counts.fold<int>(0, (a, b) => a + b);
    final maxValue = counts.isEmpty ? 1 : counts.reduce((a, b) => a > b ? a : b).clamp(1, 1 << 30);
    final active = _activeIndex;
    final tipCount = active == null ? 0 : counts[active];
    final tipDate = active == null ? '' : _dayLabel('${rows[active]['date'] ?? ''}');

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Đóng góp theo thời gian',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '14 ngày gần nhất · Tổng số: $total câu',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: counts.isEmpty
                ? Center(
                    child: Text(
                      'Chưa có dữ liệu',
                      style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                    ),
                  )
                : Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < counts.length; i++) ...[
                            if (i > 0) const SizedBox(width: 4),
                            Expanded(
                              child: MouseRegion(
                                onEnter: (_) => setState(() => _activeIndex = i),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => _activeIndex = i),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: FractionallySizedBox(
                                            heightFactor: counts[i] == 0
                                                ? 0.03
                                                : (counts[i] / maxValue).clamp(0.06, 1.0),
                                            widthFactor: 1,
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 180),
                                              decoration: BoxDecoration(
                                                color: AppTheme.primaryColor.withValues(
                                                  alpha: active == i ? 1 : 0.78,
                                                ),
                                                borderRadius: BorderRadius.circular(6),
                                                boxShadow: active == i
                                                    ? [
                                                        BoxShadow(
                                                          color: AppTheme.primaryColor
                                                              .withValues(alpha: 0.25),
                                                          blurRadius: 10,
                                                          offset: const Offset(0, 4),
                                                        ),
                                                      ]
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _axisLabel('${rows[i]['date'] ?? ''}'),
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: theme.colorScheme.onSurface.withValues(
                                            alpha: active == i ? 0.85 : 0.45,
                                          ),
                                          fontWeight:
                                              active == i ? FontWeight.w800 : FontWeight.w500,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (active != null && tipCount > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 4,
                          child: IgnorePointer(
                            child: Align(
                              alignment: Alignment(
                                counts.length <= 1
                                    ? 0
                                    : ((active / (counts.length - 1)) * 2) - 1,
                                -1,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.dividerColor.withValues(alpha: 0.4),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  'Ngày $tipDate: $tipCount câu đóng góp',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _LanguageChartCard extends StatefulWidget {
  const _LanguageChartCard({required this.rows});

  final List<Map<String, dynamic>> rows;

  @override
  State<_LanguageChartCard> createState() => _LanguageChartCardState();
}

class _LanguageChartCardState extends State<_LanguageChartCard> {
  bool _expanded = false;

  static const _palette = [
    AppTheme.primaryColor,
    Color(0xFFE8A33C),
    Color(0xFFE6C35C),
    Color(0xFF4C6EF5),
    Color(0xFF74C0FC),
    Color(0xFFAE3EC9),
    Color(0xFFE8590C),
    Color(0xFF2D7D5B),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = widget.rows;
    final total = rows.fold<int>(0, (sum, row) => sum + ((row['count'] as num?)?.toInt() ?? 0));
    final visible = _expanded ? rows : rows.take(8).toList();
    final topLabel = rows.length <= 8
        ? 'Số câu đóng góp theo ngôn ngữ'
        : (_expanded
            ? 'Số câu đóng góp theo ngôn ngữ (tất cả ${rows.length})'
            : 'Số câu đóng góp theo ngôn ngữ (Top 8 ngôn ngữ)');

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Phân bổ theo ngôn ngữ',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      topLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.donut_large_rounded, size: 14, color: AppTheme.primaryColor),
                    const SizedBox(width: 6),
                    Text(
                      'Tổng: $total câu',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Chưa có dữ liệu',
                  style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                ),
              ),
            )
          else ...[
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              Builder(
                builder: (context) {
                  final count = (visible[i]['count'] as num?)?.toInt() ?? 0;
                  final ratio = total == 0 ? 0.0 : count / total;
                  final pct = (ratio * 100).round();
                  final label =
                      '${visible[i]['language_name'] ?? visible[i]['language_code'] ?? ''}';
                  final color = _palette[i % _palette.length];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            '$count câu ($pct%)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio.clamp(0.0, 1.0),
                          minHeight: 9,
                          backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                          color: color,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
            if (rows.length > 8) ...[
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.primaryColor,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    _expanded
                        ? 'Thu gọn ←'
                        : 'Xem tất cả ${rows.length} ngôn ngữ →',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _UsersPane extends StatelessWidget {
  const _UsersPane({
    required this.users,
    required this.reports,
    required this.roleCounts,
    required this.onChangeRole,
    required this.onCreateUser,
    required this.onEditUser,
    required this.onDeleteUser,
    required this.onCreateReport,
    required this.onUpdateReport,
  });

  final List<UserProfile> users;
  final List<Map<String, dynamic>> reports;
  final Map<String, dynamic> roleCounts;
  final ValueChanged<UserProfile> onChangeRole;
  final Future<void> Function() onCreateUser;
  final ValueChanged<UserProfile> onEditUser;
  final ValueChanged<UserProfile> onDeleteUser;
  final Future<void> Function() onCreateReport;
  final void Function(Map<String, dynamic> report, String status) onUpdateReport;

  int _roleCount(String role) => (roleCounts[role] as num?)?.toInt() ?? 0;

  String _reportStatusLabel(String status) => switch (status) {
        'reviewing' => 'Đang xử lý',
        'resolved' => 'Đã xử lý',
        'dismissed' => 'Bỏ qua',
        _ => 'Mở',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        Text(
          'Vai trò & phân quyền',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final role in const ['admin', 'reviewer', 'member'])
              _SurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_roleIcon(role), size: 18, color: AppTheme.primaryColor),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_roleLabel(role)} · ${_roleCount(role)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          _roleHint(role),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'Quản lý người dùng',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            FilledButton.icon(
              onPressed: onCreateUser,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Thêm'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (users.isEmpty)
          const _SurfaceCard(child: Text('Chưa có người dùng.'))
        else
          for (final user in users) ...[
            _SurfaceCard(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: _brand(context).withValues(alpha: 0.12),
                    child: Text(
                      user.displayName.isNotEmpty ? user.displayName[0].toUpperCase() : '?',
                      style: TextStyle(color: _brand(context), fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.displayName, style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(
                          user.email,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () => onChangeRole(user),
                    child: Text(_roleLabel(user.role)),
                  ),
                  IconButton(
                    tooltip: 'Sửa',
                    onPressed: () => onEditUser(user),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Xoá',
                    onPressed: () => onDeleteUser(user),
                    icon: Icon(Icons.delete_outline_rounded, color: theme.colorScheme.error),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Báo cáo vi phạm',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            OutlinedButton.icon(
              onPressed: onCreateReport,
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Thêm báo cáo'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (reports.isEmpty)
          const _SurfaceCard(child: Text('Chưa có báo cáo vi phạm.'))
        else
          for (final report in reports) ...[
            _SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${report['reason'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppTheme.accentAmber.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _reportStatusLabel('${report['status'] ?? 'open'}'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF9A6B16),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Đối tượng: ${report['target_type']}'
                    '${report['target_user_name'] != null ? ' · ${report['target_user_name']}' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if ('${report['details'] ?? ''}'.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('${report['details']}'),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => onUpdateReport(report, 'reviewing'),
                        child: const Text('Đang xử lý'),
                      ),
                      FilledButton(
                        onPressed: () => onUpdateReport(report, 'resolved'),
                        child: const Text('Đã xử lý'),
                      ),
                      TextButton(
                        onPressed: () => onUpdateReport(report, 'dismissed'),
                        child: const Text('Bỏ qua'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

IconData _roleIcon(String role) {
  switch (role) {
    case 'admin':
      return Icons.admin_panel_settings_outlined;
    case 'reviewer':
      return Icons.fact_check_outlined;
    default:
      return Icons.person_outline_rounded;
  }
}

String _roleLabel(String role) {
  switch (role) {
    case 'admin':
      return 'Admin';
    case 'reviewer':
      return 'Rà soát';
    default:
      return 'Thành viên';
  }
}

String _roleHint(String role) {
  switch (role) {
    case 'admin':
      return 'Duyệt câu, sửa bài học và phân quyền';
    case 'reviewer':
      return 'Duyệt câu và sửa bài học';
    default:
      return 'Dùng app bình thường';
  }
}
