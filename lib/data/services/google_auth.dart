import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../wiring.dart';
import 'api_client.dart';
import 'google_auth_stub.dart'
    if (dart.library.js_interop) 'google_auth_web.dart' as web_button;

class GoogleAuthUnavailable implements Exception {
  GoogleAuthUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

String? _initializedClientId;

Future<String> resolveGoogleClientId({ApiClient? api}) async {
  var clientId = googleClientId.trim();
  if (clientId.isEmpty && api != null) {
    try {
      clientId = (await api.guard(api.googleClientIdConfig())).trim();
    } catch (_) {
      clientId = '';
    }
  }
  return clientId;
}

Future<bool> initializeGoogleAuth({ApiClient? api}) async {
  final clientId = await resolveGoogleClientId(api: api);
  if (clientId.isEmpty) {
    return false;
  }
  if (_initializedClientId != clientId) {
    // Web uses clientId (asserts serverClientId == null); Android requires serverClientId.
    if (kIsWeb) {
      await GoogleSignIn.instance.initialize(clientId: clientId);
    } else {
      await GoogleSignIn.instance.initialize(serverClientId: clientId);
    }
    _initializedClientId = clientId;
  }
  return true;
}

bool get googleSupportsNativeAuthenticate =>
    GoogleSignIn.instance.supportsAuthenticate();

Stream<GoogleSignInAuthenticationEvent> get googleAuthEvents =>
    GoogleSignIn.instance.authenticationEvents;

Widget? buildGoogleWebButton({required bool isRegister}) =>
    web_button.buildGoogleWebSignInButton(isRegister: isRegister);

/// Returns a Google ID token or OAuth access token for `/v1/auth/google`.
Future<String> signInWithGoogleIdToken({ApiClient? api}) async {
  final ready = await initializeGoogleAuth(api: api);
  if (!ready) {
    throw GoogleAuthUnavailable(
      'Chưa cấu hình Google Web Client ID (GOOGLE_CLIENT_IDS trên máy chủ). Hãy thêm Client ID từ Google Cloud Console.',
    );
  }

  final google = GoogleSignIn.instance;
  try {
    if (google.supportsAuthenticate()) {
      final account = await google.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw GoogleAuthUnavailable('Google không trả về id_token.');
      }
      return token;
    }

    // Fallback for platforms (Web) where authenticate() is unsupported.
    final authz = await google.authorizationClient.authorizeScopes(
      const ['openid', 'email', 'profile'],
    );
    if (authz.accessToken.isEmpty) {
      throw GoogleAuthUnavailable('Google không trả về token xác thực.');
    }
    return authz.accessToken;
  } on GoogleSignInException catch (error) {
    if (error.code == GoogleSignInExceptionCode.canceled) {
      throw GoogleAuthUnavailable('Bạn đã hủy đăng nhập Google.');
    }
    throw GoogleAuthUnavailable(
      error.description?.isNotEmpty == true
          ? 'Lỗi đăng nhập Google (${error.code.name}): ${error.description}'
          : 'Không thể đăng nhập bằng Google (${error.code.name}).',
    );
  }
}
