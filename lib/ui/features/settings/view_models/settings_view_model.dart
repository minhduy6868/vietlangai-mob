import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';

class SettingsState {
  const SettingsState({
    required this.themeMode,
    required this.locale,
    required this.textScale,
    required this.defaultEthnicLang,
    required this.autoPlayTts,
    required this.saveTranslationHistory,
    required this.notifyContributionApproved,
    required this.notifyContributionRejected,
    required this.notifyNewLessons,
    required this.notifyAppUpdates,
    required this.notifyEmail,
    required this.contributionPrivate,
  });

  final ThemeMode themeMode;
  final Locale locale;
  final double textScale;
  final String? defaultEthnicLang;
  final bool autoPlayTts;
  final bool saveTranslationHistory;
  final bool notifyContributionApproved;
  final bool notifyContributionRejected;
  final bool notifyNewLessons;
  final bool notifyAppUpdates;
  final bool notifyEmail;
  final bool contributionPrivate;

  SettingsState copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    double? textScale,
    String? defaultEthnicLang,
    bool clearDefaultEthnicLang = false,
    bool? autoPlayTts,
    bool? saveTranslationHistory,
    bool? notifyContributionApproved,
    bool? notifyContributionRejected,
    bool? notifyNewLessons,
    bool? notifyAppUpdates,
    bool? notifyEmail,
    bool? contributionPrivate,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      textScale: textScale ?? this.textScale,
      defaultEthnicLang:
          clearDefaultEthnicLang ? null : (defaultEthnicLang ?? this.defaultEthnicLang),
      autoPlayTts: autoPlayTts ?? this.autoPlayTts,
      saveTranslationHistory: saveTranslationHistory ?? this.saveTranslationHistory,
      notifyContributionApproved:
          notifyContributionApproved ?? this.notifyContributionApproved,
      notifyContributionRejected:
          notifyContributionRejected ?? this.notifyContributionRejected,
      notifyNewLessons: notifyNewLessons ?? this.notifyNewLessons,
      notifyAppUpdates: notifyAppUpdates ?? this.notifyAppUpdates,
      notifyEmail: notifyEmail ?? this.notifyEmail,
      contributionPrivate: contributionPrivate ?? this.contributionPrivate,
    );
  }
}

class SettingsViewModel extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final preferences = ref.watch(preferenceStoreProvider);
    return SettingsState(
      themeMode: preferences.themeMode,
      locale: preferences.locale,
      textScale: preferences.textScale,
      defaultEthnicLang: preferences.defaultEthnicLang,
      autoPlayTts: preferences.autoPlayTts,
      saveTranslationHistory: preferences.saveTranslationHistory,
      notifyContributionApproved: preferences.notifyContributionApproved,
      notifyContributionRejected: preferences.notifyContributionRejected,
      notifyNewLessons: preferences.notifyNewLessons,
      notifyAppUpdates: preferences.notifyAppUpdates,
      notifyEmail: preferences.notifyEmail,
      contributionPrivate: preferences.contributionPrivate,
    );
  }

  Future<void> setTheme(ThemeMode mode) async {
    await ref.read(preferenceStoreProvider).setThemeMode(mode);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setLocale(Locale locale) async {
    await ref.read(preferenceStoreProvider).setLocale(locale);
    state = state.copyWith(locale: locale);
  }

  Future<void> setTextScale(double scale) async {
    await ref.read(preferenceStoreProvider).setTextScale(scale);
    state = state.copyWith(textScale: scale);
  }

  Future<void> setDefaultEthnicLang(String? code) async {
    await ref.read(preferenceStoreProvider).setDefaultEthnicLang(code);
    state = state.copyWith(
      defaultEthnicLang: code,
      clearDefaultEthnicLang: code == null || code.isEmpty,
    );
  }

  Future<void> setAutoPlayTts(bool value) async {
    await ref.read(preferenceStoreProvider).setAutoPlayTts(value);
    state = state.copyWith(autoPlayTts: value);
  }

  Future<void> setSaveTranslationHistory(bool value) async {
    await ref.read(preferenceStoreProvider).setSaveTranslationHistory(value);
    state = state.copyWith(saveTranslationHistory: value);
  }

  Future<void> setNotifyContributionApproved(bool value) async {
    await ref.read(preferenceStoreProvider).setNotifyContributionApproved(value);
    state = state.copyWith(notifyContributionApproved: value);
  }

  Future<void> setNotifyContributionRejected(bool value) async {
    await ref.read(preferenceStoreProvider).setNotifyContributionRejected(value);
    state = state.copyWith(notifyContributionRejected: value);
  }

  Future<void> setNotifyNewLessons(bool value) async {
    await ref.read(preferenceStoreProvider).setNotifyNewLessons(value);
    state = state.copyWith(notifyNewLessons: value);
  }

  Future<void> setNotifyAppUpdates(bool value) async {
    await ref.read(preferenceStoreProvider).setNotifyAppUpdates(value);
    state = state.copyWith(notifyAppUpdates: value);
  }

  Future<void> setNotifyEmail(bool value) async {
    await ref.read(preferenceStoreProvider).setNotifyEmail(value);
    state = state.copyWith(notifyEmail: value);
  }

  Future<void> setContributionPrivate(bool value) async {
    await ref.read(preferenceStoreProvider).setContributionPrivate(value);
    state = state.copyWith(contributionPrivate: value);
  }
}

final settingsViewModelProvider =
    NotifierProvider<SettingsViewModel, SettingsState>(SettingsViewModel.new);
