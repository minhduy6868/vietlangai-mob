import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class PreferenceStore {
  ThemeMode get themeMode;
  Locale get locale;
  double get textScale;
  String? get defaultEthnicLang;
  bool get autoPlayTts;
  bool get saveTranslationHistory;
  bool get notifyContributionApproved;
  bool get notifyContributionRejected;
  bool get notifyNewLessons;
  bool get notifyAppUpdates;
  bool get notifyEmail;
  bool get contributionPrivate;

  Future<void> setThemeMode(ThemeMode mode);
  Future<void> setLocale(Locale locale);
  Future<void> setTextScale(double scale);
  Future<void> setDefaultEthnicLang(String? code);
  Future<void> setAutoPlayTts(bool value);
  Future<void> setSaveTranslationHistory(bool value);
  Future<void> setNotifyContributionApproved(bool value);
  Future<void> setNotifyContributionRejected(bool value);
  Future<void> setNotifyNewLessons(bool value);
  Future<void> setNotifyAppUpdates(bool value);
  Future<void> setNotifyEmail(bool value);
  Future<void> setContributionPrivate(bool value);
}

class SharedPreferenceStore implements PreferenceStore {
  SharedPreferenceStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  ThemeMode get themeMode {
    return switch (_prefs.getString('theme')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  @override
  Locale get locale => Locale(_prefs.getString('locale') ?? 'vi');

  @override
  double get textScale => (_prefs.getDouble('text_scale') ?? 1.0).clamp(0.85, 1.35);

  @override
  String? get defaultEthnicLang {
    final value = _prefs.getString('default_ethnic_lang');
    if (value == null || value.isEmpty) return null;
    return value;
  }

  @override
  bool get autoPlayTts => _prefs.getBool('auto_play_tts') ?? false;

  @override
  bool get saveTranslationHistory => _prefs.getBool('save_translation_history') ?? true;

  @override
  bool get notifyContributionApproved => _prefs.getBool('notify_contrib_approved') ?? true;

  @override
  bool get notifyContributionRejected => _prefs.getBool('notify_contrib_rejected') ?? true;

  @override
  bool get notifyNewLessons => _prefs.getBool('notify_new_lessons') ?? true;

  @override
  bool get notifyAppUpdates => _prefs.getBool('notify_app_updates') ?? true;

  @override
  bool get notifyEmail => _prefs.getBool('notify_email') ?? false;

  @override
  bool get contributionPrivate => _prefs.getBool('contribution_private') ?? false;

  @override
  Future<void> setThemeMode(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    return _prefs.setString('theme', value);
  }

  @override
  Future<void> setLocale(Locale locale) => _prefs.setString('locale', locale.languageCode);

  @override
  Future<void> setTextScale(double scale) =>
      _prefs.setDouble('text_scale', scale.clamp(0.85, 1.35));

  @override
  Future<void> setDefaultEthnicLang(String? code) async {
    if (code == null || code.isEmpty) {
      await _prefs.remove('default_ethnic_lang');
    } else {
      await _prefs.setString('default_ethnic_lang', code);
    }
  }

  @override
  Future<void> setAutoPlayTts(bool value) => _prefs.setBool('auto_play_tts', value);

  @override
  Future<void> setSaveTranslationHistory(bool value) =>
      _prefs.setBool('save_translation_history', value);

  @override
  Future<void> setNotifyContributionApproved(bool value) =>
      _prefs.setBool('notify_contrib_approved', value);

  @override
  Future<void> setNotifyContributionRejected(bool value) =>
      _prefs.setBool('notify_contrib_rejected', value);

  @override
  Future<void> setNotifyNewLessons(bool value) => _prefs.setBool('notify_new_lessons', value);

  @override
  Future<void> setNotifyAppUpdates(bool value) => _prefs.setBool('notify_app_updates', value);

  @override
  Future<void> setNotifyEmail(bool value) => _prefs.setBool('notify_email', value);

  @override
  Future<void> setContributionPrivate(bool value) =>
      _prefs.setBool('contribution_private', value);
}

class MemoryPreferenceStore implements PreferenceStore {
  MemoryPreferenceStore({
    this.themeMode = ThemeMode.system,
    this.locale = const Locale('vi'),
    this.textScale = 1.0,
    this.defaultEthnicLang,
    this.autoPlayTts = false,
    this.saveTranslationHistory = true,
    this.notifyContributionApproved = true,
    this.notifyContributionRejected = true,
    this.notifyNewLessons = true,
    this.notifyAppUpdates = true,
    this.notifyEmail = false,
    this.contributionPrivate = false,
  });

  @override
  ThemeMode themeMode;

  @override
  Locale locale;

  @override
  double textScale;

  @override
  String? defaultEthnicLang;

  @override
  bool autoPlayTts;

  @override
  bool saveTranslationHistory;

  @override
  bool notifyContributionApproved;

  @override
  bool notifyContributionRejected;

  @override
  bool notifyNewLessons;

  @override
  bool notifyAppUpdates;

  @override
  bool notifyEmail;

  @override
  bool contributionPrivate;

  @override
  Future<void> setThemeMode(ThemeMode mode) async => themeMode = mode;

  @override
  Future<void> setLocale(Locale value) async => locale = value;

  @override
  Future<void> setTextScale(double scale) async => textScale = scale.clamp(0.85, 1.35);

  @override
  Future<void> setDefaultEthnicLang(String? code) async => defaultEthnicLang = code;

  @override
  Future<void> setAutoPlayTts(bool value) async => autoPlayTts = value;

  @override
  Future<void> setSaveTranslationHistory(bool value) async => saveTranslationHistory = value;

  @override
  Future<void> setNotifyContributionApproved(bool value) async =>
      notifyContributionApproved = value;

  @override
  Future<void> setNotifyContributionRejected(bool value) async =>
      notifyContributionRejected = value;

  @override
  Future<void> setNotifyNewLessons(bool value) async => notifyNewLessons = value;

  @override
  Future<void> setNotifyAppUpdates(bool value) async => notifyAppUpdates = value;

  @override
  Future<void> setNotifyEmail(bool value) async => notifyEmail = value;

  @override
  Future<void> setContributionPrivate(bool value) async => contributionPrivate = value;
}
