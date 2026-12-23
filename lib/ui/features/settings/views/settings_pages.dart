import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/services/api_client.dart';
import '../../../../data/session_profile.dart';
import '../../../../data/wiring.dart';
import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/app_feedback.dart';
import '../../../core/app_theme.dart';
import '../../auth/view_models/auth_session.dart';
import '../view_models/settings_view_model.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/settings_widgets.dart';

Future<void> _refreshProfile(WidgetRef ref, UserProfile user, String? avatar, String? bio) {
  return ref.read(sessionProfileProvider.notifier).save(
        id: user.id,
        displayName: user.displayName,
        email: user.email,
        role: user.role,
        avatarUrl: avatar ?? '',
        bio: bio ?? '',
      );
}

class ProfileEditPage extends ConsumerStatefulWidget {
  const ProfileEditPage({super.key});

  @override
  ConsumerState<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends ConsumerState<ProfileEditPage> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _bio;
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(sessionProfileProvider);
    final user = ref.read(authSessionProvider).asData?.value.user;
    _name = TextEditingController(text: user?.displayName ?? profile.displayName ?? '');
    _email = TextEditingController(text: user?.email ?? profile.email ?? '');
    _bio = TextEditingController(text: profile.bio ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    if (_uploading) return;
    PlatformFile? file = null;
    try {
      final picked = await FilePicker.pickFiles(type: FileType.image, withData: true);
      if (picked == null || picked.files.isEmpty || !mounted) return;
      file = picked.files.single;
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, 'Không mở được ảnh ($e)', tone: AppFeedbackTone.error);
      return;
    }
    if (file == null) return;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) return;
    setState(() => _uploading = true);
    try {
      final api = ref.read(apiClientProvider);
      final (user, avatar, bio) = await api.guard(
        api.uploadAvatar(bytes: bytes, filename: file.name),
      );
      await _refreshProfile(ref, user, avatar, bio);
      await ref.read(authSessionProvider.notifier).markAuthenticated(user);
      if (!mounted) return;
      showAppSnack(context, 'Đã cập nhật ảnh đại diện', tone: AppFeedbackTone.success);
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, 'Không đổi được ảnh: $e', tone: AppFeedbackTone.error);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final api = ref.read(apiClientProvider);
      final (user, avatar, bio) = await api.guard(
        api.updateProfile(
          displayName: _name.text.trim(),
          email: _email.text.trim(),
          bio: _bio.text.trim(),
        ),
      );
      await _refreshProfile(ref, user, avatar, bio);
      await ref.read(authSessionProvider.notifier).markAuthenticated(user);
      if (!mounted) return;
      showAppSnack(context, 'Đã lưu hồ sơ', tone: AppFeedbackTone.success);
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : '$e';
      showAppSnack(context, 'Không lưu được: $msg', tone: AppFeedbackTone.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProfileProvider);
    final api = ref.watch(apiClientProvider);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Chỉnh sửa hồ sơ')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Center(
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
                  backgroundImage: profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty
                      ? NetworkImage(api.resolveUrl(profile.avatarUrl!))
                      : null,
                  child: profile.avatarUrl == null || profile.avatarUrl!.isEmpty
                      ? Text(profile.initials, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22))
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: AppTheme.primaryColor,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _uploading ? null : _pickAvatar,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: _uploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Họ và tên', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bio,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Giới thiệu bản thân',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Đang lưu...' : 'Lưu thay đổi'),
          ),
        ],
      ),
    );
  }
}

class ChangePasswordPage extends ConsumerStatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_next.text.length < 8) {
      showAppSnack(context, 'Mật khẩu mới tối thiểu 8 ký tự', tone: AppFeedbackTone.warning);
      return;
    }
    if (_next.text != _confirm.text) {
      showAppSnack(context, 'Xác nhận mật khẩu không khớp', tone: AppFeedbackTone.warning);
      return;
    }
    setState(() => _busy = true);
    try {
      final api = ref.read(apiClientProvider);
      await api.guard(
        api.changePassword(currentPassword: _current.text, newPassword: _next.text),
      );
      await ref.read(tokenStoreProvider).clear();
      await ref.read(sessionProfileProvider.notifier).clear();
      await ref.read(authSessionProvider.notifier).refreshSession();
      if (!mounted) return;
      showAppSnack(
        context,
        'Đã đổi mật khẩu. Vui lòng đăng nhập lại.',
        tone: AppFeedbackTone.success,
      );
      context.go('/login');
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, 'Không đổi được mật khẩu: $e', tone: AppFeedbackTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đổi mật khẩu')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          TextField(
            controller: _current,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'Mật khẩu hiện tại',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _next,
            obscureText: _obscure,
            decoration: const InputDecoration(labelText: 'Mật khẩu mới', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirm,
            obscureText: _obscure,
            decoration: const InputDecoration(
              labelText: 'Xác nhận mật khẩu mới',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Đổi mật khẩu sẽ đăng xuất mọi thiết bị khác.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Đang cập nhật...' : 'Đổi mật khẩu'),
          ),
        ],
      ),
    );
  }
}

class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsViewModelProvider);
    final notifier = ref.read(settingsViewModelProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Giao diện')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          const SettingsSectionLabel('CHẾ ĐỘ HIỂN THỊ'),
          SettingsCard(
            children: [
              for (final item in const [
                (ThemeMode.light, 'Sáng', Icons.light_mode_outlined),
                (ThemeMode.dark, 'Tối', Icons.dark_mode_outlined),
                (ThemeMode.system, 'Theo máy', Icons.brightness_auto_outlined),
              ])
                RadioListTile<ThemeMode>(
                  value: item.$1,
                  groupValue: settings.themeMode,
                  title: Text(item.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                  secondary: Icon(item.$3, color: AppTheme.primaryColor),
                  onChanged: (v) => notifier.setTheme(v!),
                ),
            ],
          ),
          const SettingsSectionLabel('NGÔN NGỮ ỨNG DỤNG'),
          SettingsCard(
            children: [
              RadioListTile<String>(
                value: 'vi',
                groupValue: settings.locale.languageCode,
                title: const Text('Tiếng Việt', style: TextStyle(fontWeight: FontWeight.w700)),
                onChanged: (v) => notifier.setLocale(Locale(v!)),
              ),
              RadioListTile<String>(
                value: 'en',
                groupValue: settings.locale.languageCode,
                title: const Text('English', style: TextStyle(fontWeight: FontWeight.w700)),
                onChanged: (v) => notifier.setLocale(Locale(v!)),
              ),
            ],
          ),
          const SettingsSectionLabel('CỠ CHỮ'),
          SettingsCard(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Text(
                  'Xem trước: Ngôn Sắc Việt',
                  textScaler: TextScaler.linear(settings.textScale),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              Slider(
                value: settings.textScale,
                min: 0.85,
                max: 1.35,
                divisions: 10,
                label: '${(settings.textScale * 100).round()}%',
                onChanged: notifier.setTextScale,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ],
      ),
    );
  }
}

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsViewModelProvider);
    final notifier = ref.read(settingsViewModelProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsCard(
            children: [
              SettingsSwitchTile(
                icon: Icons.check_circle_outline,
                title: 'Đóng góp được duyệt',
                subtitle: 'Báo khi câu của bạn được phê duyệt',
                value: settings.notifyContributionApproved,
                onChanged: (v) async {
                  await notifier.setNotifyContributionApproved(v);
                  if (context.mounted) {
                    showAppSnack(context, v ? 'Đã bật thông báo duyệt' : 'Đã tắt thông báo duyệt');
                  }
                },
              ),
              SettingsSwitchTile(
                icon: Icons.cancel_outlined,
                title: 'Câu dịch bị từ chối',
                subtitle: 'Báo khi đóng góp bị từ chối',
                value: settings.notifyContributionRejected,
                onChanged: (v) async {
                  await notifier.setNotifyContributionRejected(v);
                  if (context.mounted) {
                    showAppSnack(context, v ? 'Đã bật thông báo từ chối' : 'Đã tắt thông báo từ chối');
                  }
                },
              ),
              SettingsSwitchTile(
                icon: Icons.menu_book_outlined,
                title: 'Bài học mới',
                subtitle: 'Nhắc khi có học liệu mới',
                value: settings.notifyNewLessons,
                onChanged: notifier.setNotifyNewLessons,
              ),
              SettingsSwitchTile(
                icon: Icons.system_update_alt_rounded,
                title: 'Cập nhật ứng dụng',
                subtitle: 'Thông báo phiên bản mới',
                value: settings.notifyAppUpdates,
                onChanged: notifier.setNotifyAppUpdates,
              ),
              SettingsSwitchTile(
                icon: Icons.mail_outline_rounded,
                title: 'Thông báo email',
                subtitle: 'Nhận tóm tắt qua email đăng ký',
                value: settings.notifyEmail,
                onChanged: (v) async {
                  await notifier.setNotifyEmail(v);
                  if (context.mounted) {
                    showAppSnack(
                      context,
                      v
                          ? 'Đã bật email. Tóm tắt sẽ gửi khi hệ thống bật kênh email.'
                          : 'Đã tắt thông báo email',
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class LearnSettingsPage extends ConsumerWidget {
  const LearnSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsViewModelProvider);
    final notifier = ref.read(settingsViewModelProvider.notifier);
    final languages = ref.watch(languagesProvider).asData?.value ?? const <Language>[];
    final ethnic = languages.where((l) => l.code != 'vi' && l.code != 'en').toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt học tập & dịch')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          const SettingsSectionLabel('NGÔN NGỮ DÂN TỘC MẶC ĐỊNH'),
          SettingsCard(
            children: [
              ListTile(
                leading: const Icon(Icons.language_rounded, color: AppTheme.primaryColor),
                title: const Text('Chọn ngôn ngữ', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  settings.defaultEthnicLang == null
                      ? 'Chưa chọn'
                      : ethnic
                              .where((l) => l.code == settings.defaultEthnicLang)
                              .map((l) => l.nameVi)
                              .firstOrNull ??
                          settings.defaultEthnicLang!,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  final selected = await showModalBottomSheet<String>(
                    context: context,
                    showDragHandle: true,
                    builder: (context) => SafeArea(
                      child: ListView(
                        children: [
                          ListTile(
                            title: const Text('Không chọn mặc định'),
                            onTap: () => Navigator.pop(context, ''),
                          ),
                          for (final lang in ethnic)
                            ListTile(
                              title: Text(lang.nameVi),
                              subtitle: Text(lang.code.toUpperCase()),
                              selected: lang.code == settings.defaultEthnicLang,
                              onTap: () => Navigator.pop(context, lang.code),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (selected == null) return;
                  await notifier.setDefaultEthnicLang(selected.isEmpty ? null : selected);
                  if (context.mounted) {
                    showAppSnack(context, 'Đã cập nhật ngôn ngữ mặc định', tone: AppFeedbackTone.success);
                  }
                },
              ),
            ],
          ),
          const SettingsSectionLabel('DỊCH THUẬT'),
          SettingsCard(
            children: [
              SettingsSwitchTile(
                icon: Icons.volume_up_outlined,
                title: 'Tự phát âm khi dịch',
                subtitle: 'Tự động đọc kết quả sau khi dịch xong',
                value: settings.autoPlayTts,
                onChanged: (v) async {
                  await notifier.setAutoPlayTts(v);
                  if (context.mounted) {
                    showAppSnack(context, v ? 'Đã bật tự phát âm' : 'Đã tắt tự phát âm');
                  }
                },
              ),
              SettingsSwitchTile(
                icon: Icons.history_rounded,
                title: 'Lưu lịch sử dịch thuật',
                subtitle: 'Ghi lại các bản dịch trên thiết bị này',
                value: settings.saveTranslationHistory,
                onChanged: (v) async {
                  await notifier.setSaveTranslationHistory(v);
                  if (context.mounted) {
                    showAppSnack(
                      context,
                      v ? 'Sẽ lưu lịch sử dịch' : 'Đã tắt lưu lịch sử dịch',
                      tone: AppFeedbackTone.success,
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PrivacyPage extends ConsumerStatefulWidget {
  const PrivacyPage({super.key});

  @override
  ConsumerState<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends ConsumerState<PrivacyPage> {
  String _micStatus = 'Đang kiểm tra...';

  @override
  void initState() {
    super.initState();
    _refreshMic();
  }

  Future<void> _refreshMic() async {
    if (kIsWeb) {
      setState(() => _micStatus = 'Trên web: quyền micro do trình duyệt quản lý');
      return;
    }
    final PermissionStatus status;
    try {
      status = await Permission.microphone.status;
    } catch (e) {
      if (!mounted) return;
      setState(() => _micStatus = 'Không kiểm tra được quyền micro ($e)');
      return;
    }
    if (!mounted) return;
    setState(() {
      _micStatus = switch (status) {
        PermissionStatus.granted => 'Đã cấp quyền micro',
        PermissionStatus.denied => 'Chưa cấp quyền micro',
        PermissionStatus.permanentlyDenied => 'Bị từ chối vĩnh viễn — mở Cài đặt hệ thống',
        PermissionStatus.restricted => 'Bị hạn chế bởi hệ thống',
        PermissionStatus.limited => 'Quyền hạn chế',
        _ => status.toString(),
      };
    });
  }

  Future<void> _requestMic() async {
    if (kIsWeb) {
      showAppSnack(context, 'Hãy cho phép micro trong hộp thoại của trình duyệt khi dùng Dịch.');
      return;
    }
    final PermissionStatus status;
    try {
      status = await Permission.microphone.request();
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, 'Không mở được quyền micro ($e)', tone: AppFeedbackTone.error);
      return;
    }
    await _refreshMic();
    if (!mounted) return;
    if (status.isGranted) {
      showAppSnack(context, 'Đã cấp quyền micro', tone: AppFeedbackTone.success);
    } else if (status.isPermanentlyDenied) {
      await openAppSettings();
    } else {
      showAppSnack(context, 'Chưa được cấp quyền micro', tone: AppFeedbackTone.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsViewModelProvider);
    final notifier = ref.read(settingsViewModelProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Quyền riêng tư & bảo mật')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.mic_none_rounded,
                title: 'Quyền truy cập micro',
                subtitle: _micStatus,
                onTap: _requestMic,
              ),
              SettingsSwitchTile(
                icon: Icons.lock_outline_rounded,
                title: 'Ẩn dữ liệu đóng góp cá nhân',
                subtitle: 'Ưu tiên chế độ riêng tư trên thiết bị này',
                value: settings.contributionPrivate,
                onChanged: (v) async {
                  await notifier.setContributionPrivate(v);
                  if (context.mounted) {
                    showAppSnack(context, v ? 'Đã bật chế độ riêng tư' : 'Đã tắt chế độ riêng tư');
                  }
                },
              ),
              SettingsTile(
                icon: Icons.policy_outlined,
                title: 'Chính sách quyền riêng tư',
                onTap: () => showSettingsSheet(
                  context,
                  child: const StaticInfoPage(
                    title: 'Chính sách quyền riêng tư',
                    paragraphs: [
                      'Ngôn Sắc Việt thu thập thông tin tài khoản (họ tên, email, ảnh đại diện) để xác thực và cá nhân hóa trải nghiệm.',
                      'Dữ liệu đóng góp và lịch sử dịch có thể được dùng để cải thiện mô hình dịch và học liệu, theo mục tiêu bảo tồn ngôn ngữ.',
                      'Bạn có thể đổi mật khẩu, quản lý phiên đăng nhập, tắt lưu lịch sử dịch, và yêu cầu xóa/ẩn danh tài khoản trong Cài đặt.',
                      'Chúng tôi không bán dữ liệu cá nhân. Mọi truy cập máy chủ được bảo vệ bằng token đăng nhập.',
                    ],
                  ),
                ),
              ),
              SettingsTile(
                icon: Icons.devices_rounded,
                title: 'Phiên đăng nhập',
                subtitle: 'Xem và đăng xuất thiết bị khác',
                onTap: () => showSettingsSheet(context, child: const SessionsPage()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SessionsPage extends ConsumerStatefulWidget {
  const SessionsPage({super.key});

  @override
  ConsumerState<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends ConsumerState<SessionsPage> {
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final refresh = await ref.read(tokenStoreProvider).readRefresh();
      final rows = await api.guard(api.listSessions(refreshToken: refresh));
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _revokeOthers() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất thiết bị khác?'),
        content: const Text('Các phiên đăng nhập khác sẽ bị thu hồi ngay.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Đăng xuất')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final refresh = await ref.read(tokenStoreProvider).readRefresh();
      if (refresh == null || refresh.isEmpty) throw Exception('Không tìm thấy phiên hiện tại');
      final api = ref.read(apiClientProvider);
      final count = await api.guard(api.revokeOtherSessions(refresh));
      await _load();
      if (!mounted) return;
      showAppSnack(context, 'Đã thu hồi $count phiên khác', tone: AppFeedbackTone.success);
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, 'Không thu hồi được: $e', tone: AppFeedbackTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phiên đăng nhập'),
        actions: [
          IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _busy || _rows.length <= 1 ? null : _revokeOthers,
                      icon: const Icon(Icons.logout_rounded),
                      label: Text(_busy ? 'Đang xử lý...' : 'Đăng xuất khỏi thiết bị khác'),
                    ),
                    const SizedBox(height: 12),
                    SettingsCard(
                      children: [
                        if (_rows.isEmpty)
                          const ListTile(title: Text('Không có phiên đang hoạt động'))
                        else
                          for (final row in _rows)
                            ListTile(
                              leading: Icon(
                                row['current'] == true
                                    ? Icons.phone_android_rounded
                                    : Icons.devices_other_rounded,
                                color: AppTheme.primaryColor,
                              ),
                              title: Text(
                                row['current'] == true ? 'Thiết bị hiện tại' : 'Thiết bị khác',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                [
                                  if ('${row['user_agent'] ?? ''}'.isNotEmpty) '${row['user_agent']}',
                                  if ('${row['created_at'] ?? ''}'.isNotEmpty)
                                    'Tạo: ${row['created_at']}',
                                  'Hết hạn: ${row['expires_at']}',
                                ].join('\n'),
                              ),
                              isThreeLine: true,
                            ),
                      ],
                    ),
                  ],
                ),
    );
  }
}

class FeedbackPage extends ConsumerStatefulWidget {
  const FeedbackPage({super.key});

  @override
  ConsumerState<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends ConsumerState<FeedbackPage> {
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String _category = 'feedback';
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subject.text.trim().length < 3 || _body.text.trim().length < 5) {
      showAppSnack(context, 'Vui lòng nhập đủ tiêu đề và nội dung', tone: AppFeedbackTone.warning);
      return;
    }
    setState(() => _busy = true);
    try {
      final api = ref.read(apiClientProvider);
      final email = ref.read(sessionProfileProvider).email;
      await api.guard(
        api.submitFeedback(
          category: _category,
          subject: _subject.text.trim(),
          body: _body.text.trim(),
          contactEmail: email,
        ),
      );
      if (!mounted) return;
      showAppSnack(context, 'Đã gửi phản hồi. Cảm ơn bạn!', tone: AppFeedbackTone.success);
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : '$e';
      showAppSnack(context, 'Không gửi được: $msg', tone: AppFeedbackTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gửi phản hồi / báo lỗi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Loại', border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'feedback', child: Text('Góp ý')),
              DropdownMenuItem(value: 'bug', child: Text('Báo lỗi')),
              DropdownMenuItem(value: 'feature', child: Text('Đề xuất tính năng')),
            ],
            onChanged: (v) => setState(() => _category = v ?? 'feedback'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subject,
            decoration: const InputDecoration(labelText: 'Tiêu đề', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Nội dung',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Đang gửi...' : 'Gửi phản hồi'),
          ),
        ],
      ),
    );
  }
}

class StaticInfoPage extends StatelessWidget {
  const StaticInfoPage({
    super.key,
    required this.title,
    required this.paragraphs,
  });

  final String title;
  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          for (final p in paragraphs) ...[
            Text(p, style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.45)),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class FaqPage extends StatelessWidget {
  const FaqPage({super.key});

  static const _items = [
    (
      'Làm sao để đóng góp câu?',
      'Vào tab Đóng góp → Đóng góp câu mới, nhập câu tiếng Việt và bản dịch tiếng dân tộc rồi gửi.'
    ),
    (
      'Tại sao cần đăng nhập?',
      'Đăng nhập để đồng bộ lịch sử đóng góp, nhận thông báo duyệt và quản lý hồ sơ cá nhân.'
    ),
    (
      'Ứng dụng có lưu micro không?',
      'Micro chỉ dùng khi bạn chủ động ghi âm/dịch giọng nói. Bạn có thể thu hồi quyền trong Cài đặt.'
    ),
    (
      'Lịch sử dịch lưu ở đâu?',
      'Mặc định lưu trên thiết bị. Bạn có thể tắt trong Cài đặt học tập & dịch.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Câu hỏi thường gặp')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = _items[index];
          return SettingsCard(
            children: [
              ExpansionTile(
                title: Text(item.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [Text(item.$2)],
              ),
            ],
          );
        },
      ),
    );
  }
}

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _version = '...';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (!mounted) return;
      setState(() => _version = '${info.version}+${info.buildNumber}');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Về Ngôn Sắc Việt')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsCard(
            children: [
              const ListTile(
                leading: Icon(Icons.auto_stories_rounded, color: AppTheme.primaryColor),
                title: Text('Ngôn Sắc Việt', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('Dịch · Học · Di sản tiếng dân tộc'),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline, color: AppTheme.primaryColor),
                title: const Text('Phiên bản'),
                subtitle: Text(_version),
              ),
              SettingsTile(
                icon: Icons.description_outlined,
                title: 'Điều khoản sử dụng',
                onTap: () => showSettingsSheet(
                  context,
                  child: const StaticInfoPage(
                    title: 'Điều khoản sử dụng',
                    paragraphs: [
                      'Khi dùng Ngôn Sắc Việt, bạn đồng ý đóng góp nội dung tôn trọng văn hóa, không spam và không gửi nội dung xúc phạm.',
                      'Nội dung đóng góp có thể được duyệt, chỉnh sửa trạng thái hoặc từ chối bởi đội ngũ quản trị.',
                      'Ứng dụng cung cấp dịch vụ “nguyên trạng”; chất lượng dịch AI có thể thay đổi theo từng ngôn ngữ.',
                      'Việc tiếp tục sử dụng đồng nghĩa bạn chấp nhận các điều khoản này và chính sách quyền riêng tư.',
                    ],
                  ),
                ),
              ),
              SettingsTile(
                icon: Icons.mail_outline,
                title: 'Liên hệ nhóm phát triển',
                subtitle: 'thambtl.23it@vku.udn.vn',
                onTap: () async {
                  final uri = Uri(
                    scheme: 'mailto',
                    path: 'thambtl.23it@vku.udn.vn',
                    queryParameters: {'subject': '[Ngôn Sắc Việt] Liên hệ'},
                  );
                  final ok = await launchUrl(uri);
                  if (!context.mounted) return;
                  if (!ok) {
                    showAppSnack(context, 'Không mở được ứng dụng email', tone: AppFeedbackTone.error);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Ngôn Sắc Việt - Gìn giữ tiếng nói, kết nối văn hóa',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
                ),
          ),
        ],
      ),
    );
  }
}
