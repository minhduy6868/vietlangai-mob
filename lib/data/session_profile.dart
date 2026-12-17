import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionProfile {
  const SessionProfile({
    this.id,
    this.displayName,
    this.email,
    this.role,
    this.avatarUrl,
    this.bio,
  });

  final String? id;
  final String? displayName;
  final String? email;
  final String? role;
  final String? avatarUrl;
  final String? bio;

  bool get isSignedIn =>
      (displayName != null && displayName!.trim().isNotEmpty) ||
      (email != null && email!.trim().isNotEmpty);

  bool get isStaff => role == 'reviewer' || role == 'admin';

  bool get isAdmin => role == 'admin';

  String get initials {
    final source = (displayName?.trim().isNotEmpty == true ? displayName! : email ?? '').trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+|@')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
    }
    return source.substring(0, source.length >= 2 ? 2 : 1).toUpperCase();
  }

  String get label {
    if (displayName != null && displayName!.trim().isNotEmpty) return displayName!.trim();
    if (email != null && email!.trim().isNotEmpty) return email!.trim();
    return 'Khách';
  }

  String get roleLabel {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'reviewer':
        return 'Người rà soát';
      case 'member':
        return 'Thành viên';
      default:
        return 'Khách';
    }
  }
}

class SessionProfileStore {
  SessionProfileStore(this._prefs);

  final SharedPreferences _prefs;

  SessionProfile read() {
    return SessionProfile(
      id: _prefs.getString('profile_id'),
      displayName: _prefs.getString('profile_display_name'),
      email: _prefs.getString('profile_email'),
      role: _prefs.getString('profile_role'),
      avatarUrl: _prefs.getString('profile_avatar_url'),
      bio: _prefs.getString('profile_bio'),
    );
  }

  Future<void> save({
    String? id,
    String? displayName,
    String? email,
    String? role,
    String? avatarUrl,
    String? bio,
  }) async {
    if (id != null) {
      await _prefs.setString('profile_id', id.trim());
    }
    if (displayName != null) {
      await _prefs.setString('profile_display_name', displayName.trim());
    }
    if (email != null) {
      await _prefs.setString('profile_email', email.trim());
    }
    if (role != null) {
      await _prefs.setString('profile_role', role.trim());
    }
    if (avatarUrl != null) {
      if (avatarUrl.trim().isEmpty) {
        await _prefs.remove('profile_avatar_url');
      } else {
        await _prefs.setString('profile_avatar_url', avatarUrl.trim());
      }
    }
    if (bio != null) {
      if (bio.trim().isEmpty) {
        await _prefs.remove('profile_bio');
      } else {
        await _prefs.setString('profile_bio', bio.trim());
      }
    }
  }

  Future<void> clear() async {
    await _prefs.remove('profile_id');
    await _prefs.remove('profile_display_name');
    await _prefs.remove('profile_email');
    await _prefs.remove('profile_role');
    await _prefs.remove('profile_avatar_url');
    await _prefs.remove('profile_bio');
  }
}

final sessionProfileStoreProvider = Provider<SessionProfileStore>(
  (ref) => throw StateError('SessionProfileStore is missing'),
);

final sessionProfileProvider = NotifierProvider<SessionProfileNotifier, SessionProfile>(
  SessionProfileNotifier.new,
);

class SessionProfileNotifier extends Notifier<SessionProfile> {
  @override
  SessionProfile build() => ref.watch(sessionProfileStoreProvider).read();

  Future<void> save({
    String? id,
    String? displayName,
    String? email,
    String? role,
    String? avatarUrl,
    String? bio,
  }) async {
    await ref.read(sessionProfileStoreProvider).save(
          id: id,
          displayName: displayName,
          email: email,
          role: role,
          avatarUrl: avatarUrl,
          bio: bio,
        );
    state = ref.read(sessionProfileStoreProvider).read();
  }

  Future<void> clear() async {
    await ref.read(sessionProfileStoreProvider).clear();
    state = const SessionProfile();
  }
}
