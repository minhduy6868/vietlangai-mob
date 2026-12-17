import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ngon_sac_viet/l10n/app_localizations.dart';

import '../features/admin/views/admin_view.dart';
import '../features/auth/view_models/auth_session.dart';
import '../features/auth/views/login_view.dart';
import '../features/contribute/views/contribute_view.dart';
import '../features/heritage/views/heritage_views.dart';
import '../features/landing/views/landing_view.dart';
import '../features/learn/views/learn_views.dart';
import '../features/settings/view_models/settings_view_model.dart';
import '../features/settings/views/settings_pages.dart';
import '../features/settings/views/settings_view.dart';
import '../features/translate/views/translate_view.dart';
import 'app_routes.dart';
import 'app_shell.dart';
import 'app_theme.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    // Must follow browser path (/app/login → /login), not always /translate.
    initialLocation: resolveInitialLocation(),
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      if (path.length > 1 && path.endsWith('/')) {
        return path.substring(0, path.length - 1);
      }
      final authAsync = ref.read(authSessionProvider);
      final loc = state.matchedLocation;
      final onAuthGate = loc == '/login' || loc == '/register';
      // Never bounce auth screens while session is still restoring.
      if (authAsync.isLoading || !authAsync.hasValue) {
        return null;
      }
      final auth = authAsync.requireValue;
      // Only signed-in users leave login/register → next / staff admin / translate.
      if (auth.isAuthenticated && onAuthGate) {
        final next = state.uri.queryParameters['next'];
        if (next != null && next.isNotEmpty) return next;
        final role = auth.user?.role;
        if (role == 'admin' || role == 'reviewer') return '/admin';
        return '/translate';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (context, state) => '/translate'),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const LandingView(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/translate',
                builder: (context, state) => const TranslateView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/heritage',
                builder: (context, state) => const HeritageListView(),
                routes: [
                  GoRoute(
                    path: ':slug',
                    builder: (context, state) =>
                        HeritageDetailView(slug: state.pathParameters['slug']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/learn',
                builder: (context, state) => const LearnListView(),
                routes: [
                  GoRoute(
                    path: ':lessonId',
                    builder: (context, state) =>
                        QuizView(lessonId: state.pathParameters['lessonId']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/contribute',
                builder: (context, state) => const ContributeView(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsView(),
        routes: [
          GoRoute(
            path: 'profile',
            builder: (context, state) => const ProfileEditPage(),
          ),
          GoRoute(
            path: 'password',
            builder: (context, state) => const ChangePasswordPage(),
          ),
          GoRoute(
            path: 'appearance',
            builder: (context, state) => const AppearancePage(),
          ),
          GoRoute(
            path: 'notifications',
            builder: (context, state) => const NotificationsPage(),
          ),
          GoRoute(
            path: 'learn',
            builder: (context, state) => const LearnSettingsPage(),
          ),
          GoRoute(
            path: 'privacy',
            builder: (context, state) => const PrivacyPage(),
          ),
          GoRoute(
            path: 'sessions',
            builder: (context, state) => const SessionsPage(),
          ),
          GoRoute(
            path: 'help',
            builder: (context, state) => const HelpHubPage(),
          ),
          GoRoute(
            path: 'feedback',
            builder: (context, state) => const FeedbackPage(),
          ),
          GoRoute(
            path: 'faq',
            builder: (context, state) => const FaqPage(),
          ),
          GoRoute(
            path: 'about',
            builder: (context, state) => const AboutPage(),
          ),
          GoRoute(
            path: 'guide',
            builder: (context, state) => const StaticInfoPage(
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
          GoRoute(
            path: 'privacy-policy',
            builder: (context, state) => const StaticInfoPage(
              title: 'Chính sách quyền riêng tư',
              paragraphs: [
                'Ngôn Sắc Việt thu thập thông tin tài khoản (họ tên, email, ảnh đại diện) để xác thực và cá nhân hóa trải nghiệm.',
                'Dữ liệu đóng góp và lịch sử dịch có thể được dùng để cải thiện mô hình dịch và học liệu, theo mục tiêu bảo tồn ngôn ngữ.',
                'Bạn có thể đổi mật khẩu, quản lý phiên đăng nhập, tắt lưu lịch sử dịch, và yêu cầu xóa/ẩn danh tài khoản trong Cài đặt.',
                'Chúng tôi không bán dữ liệu cá nhân. Mọi truy cập máy chủ được bảo vệ bằng token đăng nhập.',
              ],
            ),
          ),
          GoRoute(
            path: 'terms',
            builder: (context, state) => const StaticInfoPage(
              title: 'Điều khoản sử dụng',
              paragraphs: [
                'Khi dùng Ngôn Sắc Việt, bạn đồng ý đóng góp nội dung tôn trọng văn hóa, không spam và không gửi nội dung xúc phạm.',
                'Nội dung đóng góp có thể được duyệt, chỉnh sửa trạng thái hoặc từ chối bởi đội ngũ quản trị.',
                'Ứng dụng cung cấp dịch vụ “nguyên trạng”; chất lượng dịch AI có thể thay đổi theo từng ngôn ngữ.',
                'Việc tiếp tục sử dụng đồng nghĩa bạn chấp nhận các điều khoản này và chính sách quyền riêng tư.',
              ],
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminView(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginView(
          initialRegister: state.uri.queryParameters['mode'] == 'register',
        ),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const LoginView(initialRegister: true),
      ),
    ],
  );
});

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(this._ref) {
    _subscription = _ref.listen(authSessionProvider, (_, __) {
      notifyListeners();
    });
  }

  final Ref _ref;
  late final ProviderSubscription<AsyncValue<AuthState>> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

class NgonSacVietApp extends ConsumerWidget {
  const NgonSacVietApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsViewModelProvider);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      routerConfig: ref.watch(routerProvider),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(settings.textScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
