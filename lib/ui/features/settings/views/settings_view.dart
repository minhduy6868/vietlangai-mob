import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/session_profile.dart';
import '../../../../data/wiring.dart';
import '../../../core/app_feedback.dart';
import '../../../core/app_theme.dart';
import '../../auth/view_models/auth_session.dart';
import '../view_models/settings_view_model.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/settings_widgets.dart';
import 'settings_pages.dart';

class SettingsView extends ConsumerWidget {
  const SettingsView({super.key});

  Future<void> _openSheet(BuildContext context, Widget page) {
    return showSettingsSheet(context, child: page);
  }

  String _maskEmail(String email) {
    final at = email.indexOf('@');
    if (at <= 3) return email;
    return '${email.substring(0, 7)}...${email.substring(at)}';
  }

  String _themeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Sáng',
        ThemeMode.dark => 'Tối',
        ThemeMode.system => 'Theo máy',
      };

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa tài khoản?'),
        content: const Text(
          'Thao tác này sẽ đăng xuất bạn khỏi mọi thiết bị. '
          'Nếu còn đóng góp/bài di sản, tài khoản sẽ được ẩn danh hóa thay vì xoá cứng.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Huỷ')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryColor),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa tài khoản'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final api = ref.read(apiClientProvider);
      await api.guard(api.deleteAccount());
      await ref.read(tokenStoreProvider).clear();
      await ref.read(sessionProfileProvider.notifier).clear();
      await ref.read(authSessionProvider.notifier).refreshSession();
      if (!context.mounted) return;
      showAppSnack(context, 'Đã xóa/ẩn danh tài khoản', tone: AppFeedbackTone.success);
      context.go('/login');
    } catch (e) {
      if (!context.mounted) return;
      showAppSnack(context, 'Không xóa được: $e', tone: AppFeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsViewModelProvider);
    final auth = ref.watch(authSessionProvider).asData?.value;
    final user = auth?.user;
    final profile = ref.watch(sessionProfileProvider);
    final api = ref.watch(apiClientProvider);
    final isSignedIn = user != null || profile.isSignedIn;
    final isStaff =
        (user?.role == 'admin' || user?.role == 'reviewer') || profile.isStaff;
    final displayTitle = user != null
        ? (user.displayName.isEmpty ? user.email : user.displayName)
        : profile.label;
    final displayEmail = user?.email ?? profile.email ?? '';
    final roleLabel = profile.role != null
        ? profile.roleLabel
        : (user?.role == 'admin'
            ? 'Admin'
            : (user?.role == 'reviewer' ? 'Người rà soát' : 'Thành viên'));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Cài đặt'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (isSignedIn) ...[
            SettingsCard(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  onTap: () => _openSheet(context, const ProfileEditPage()),
                  leading: CircleAvatar(
                    radius: 26,
                    backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
                    backgroundImage: profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty
                        ? NetworkImage(api.resolveUrl(profile.avatarUrl!))
                        : null,
                    child: profile.avatarUrl == null || profile.avatarUrl!.isEmpty
                        ? Text(
                            profile.initials,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          )
                        : null,
                  ),
                  title: Text(displayTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (displayEmail.isNotEmpty)
                        Text(
                          _maskEmail(displayEmail),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        roleLabel,
                        style: const TextStyle(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
                SettingsTile(
                  icon: Icons.person_outline_rounded,
                  title: 'Chỉnh sửa hồ sơ',
                  onTap: () => _openSheet(context, const ProfileEditPage()),
                ),
                SettingsTile(
                  icon: Icons.lock_reset_rounded,
                  title: 'Đổi mật khẩu',
                  onTap: () => _openSheet(context, const ChangePasswordPage()),
                ),
                if (isStaff)
                  SettingsTile(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Quản trị',
                    subtitle: 'Duyệt câu, thống kê, phân quyền',
                    onTap: () => context.push('/admin'),
                  ),
                SettingsTile(
                  icon: Icons.delete_forever_outlined,
                  title: 'Xóa tài khoản',
                  danger: true,
                  onTap: () => _deleteAccount(context, ref),
                ),
              ],
            ),
          ] else ...[
            SettingsCard(
              children: [
                SettingsTile(
                  icon: Icons.login_rounded,
                  title: 'Đăng nhập',
                  subtitle: 'Đồng bộ hồ sơ và đóng góp',
                  onTap: () => context.go('/login?next=/settings'),
                ),
                SettingsTile(
                  icon: Icons.person_add_alt_1_rounded,
                  title: 'Đăng ký',
                  onTap: () => context.go('/register'),
                ),
              ],
            ),
          ],
          const SettingsSectionLabel('TÙY CHỈNH ỨNG DỤNG'),
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.palette_outlined,
                title: 'Giao diện',
                subtitle: '${_themeLabel(settings.themeMode)} · Cỡ chữ ${(settings.textScale * 100).round()}%',
                onTap: () => _openSheet(context, const AppearancePage()),
              ),
              SettingsTile(
                icon: Icons.translate_rounded,
                title: 'Ngôn ngữ ứng dụng',
                subtitle: settings.locale.languageCode == 'en' ? 'English' : 'Tiếng Việt',
                onTap: () => _openSheet(context, const AppearancePage()),
              ),
              SettingsTile(
                icon: Icons.text_fields_rounded,
                title: 'Cỡ chữ và hiển thị',
                subtitle: 'Điều chỉnh cách hiển thị',
                onTap: () => _openSheet(context, const AppearancePage()),
              ),
            ],
          ),
          const SettingsSectionLabel('TRẢI NGHIỆM NGÔN SẮC VIỆT'),
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.menu_book_outlined,
                title: 'Cài đặt học tập',
                subtitle: 'Ngôn ngữ yêu thích, giọng đọc',
                onTap: () => _openSheet(context, const LearnSettingsPage()),
              ),
              SettingsTile(
                icon: Icons.notifications_none_rounded,
                title: 'Thông báo',
                subtitle: 'Thông báo xét duyệt, bài học',
                onTap: () => _openSheet(context, const NotificationsPage()),
              ),
              SettingsTile(
                icon: Icons.storage_outlined,
                title: 'Quản lý đóng góp',
                subtitle: 'Quyền riêng tư và dữ liệu đóng góp',
                onTap: () => _openSheet(context, const PrivacyPage()),
              ),
            ],
          ),
          const SettingsSectionLabel('KHÁC'),
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.verified_user_outlined,
                title: 'Bảo mật và quyền riêng tư',
                onTap: () => _openSheet(context, const PrivacyPage()),
              ),
              SettingsTile(
                icon: Icons.help_outline_rounded,
                title: 'Trợ giúp và phản hồi',
                onTap: () => _openSheet(context, const HelpHubPage()),
              ),
              SettingsTile(
                icon: Icons.info_outline_rounded,
                title: 'Về Ngôn Sắc Việt',
                subtitle: 'Phiên bản 1.0.0',
                onTap: () => _openSheet(context, const AboutPage()),
              ),
            ],
          ),
          if (isSignedIn) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                side: const BorderSide(color: AppTheme.primaryColor),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () async {
                await ref.read(authSessionProvider.notifier).logout();
                if (!context.mounted) return;
                showAppSnack(context, 'Đã đăng xuất', tone: AppFeedbackTone.success);
                context.go('/login');
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Đăng xuất', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Ngôn Sắc Việt - Gìn giữ tiếng nói, kết nối văn hóa',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                ),
          ),
        ],
      ),
    );
  }
}

class HelpHubPage extends StatelessWidget {
  const HelpHubPage({super.key});

  Future<void> _open(BuildContext context, Widget page) {
    return showSettingsSheet(context, child: page);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trợ giúp và phản hồi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.school_outlined,
                title: 'Hướng dẫn sử dụng',
                onTap: () => _open(
                  context,
                  const StaticInfoPage(
                    title: 'Hướng dẫn sử dụng',
                    paragraphs: [
                      '1. Tab Dịch: chọn ngôn ngữ nguồn/đích, nhập câu hoặc dùng micro/ảnh để dịch.',
                      '2. Tab Di sản: xem bài viết, ảnh và video văn hóa các dân tộc.',
                      '3. Tab Học: học flashcard và làm quiz theo bài học.',
                      '4. Tab Đóng góp: gửi câu dịch để cộng đồng và quản trị viên duyệt.',
                      '5. Vào Cài đặt để chỉnh hồ sơ, giao diện, thông báo và quyền riêng tư.',
                    ],
                  ),
                ),
              ),
              SettingsTile(
                icon: Icons.quiz_outlined,
                title: 'Câu hỏi thường gặp (FAQ)',
                onTap: () => _open(context, const FaqPage()),
              ),
              SettingsTile(
                icon: Icons.feedback_outlined,
                title: 'Gửi phản hồi / báo lỗi',
                onTap: () => _open(context, const FeedbackPage()),
              ),
              SettingsTile(
                icon: Icons.mail_outline,
                title: 'Liên hệ nhóm phát triển',
                onTap: () => _open(context, const AboutPage()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
