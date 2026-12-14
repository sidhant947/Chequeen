import 'package:flutter_riverpod/legacy.dart';

import 'package:chequeen/core/storage.dart';
import 'package:chequeen/core/models.dart';
import 'package:chequeen/core/providers.dart';

class SettingsViewModel extends StateNotifier<AppSettings> {
  SettingsViewModel({required this.settingsService})
    : super(settingsService.getSettings());

  final SettingsService settingsService;

  Future<void> toggleColorblindMode(bool value) async {
    state = state.copyWith(isColorblindMode: value);
    await settingsService.saveSettings(state);
  }

  Future<void> toggleAutoCrossDisabled(bool value) async {
    state = state.copyWith(isAutoCrossDisabled: value);
    await settingsService.saveSettings(state);
  }
}

final settingsProvider = StateNotifierProvider<SettingsViewModel, AppSettings>((
  ref,
) {
  final settingsService = ref.watch(settingsServiceProvider);
  return SettingsViewModel(settingsService: settingsService);
});
