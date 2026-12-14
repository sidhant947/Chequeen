import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chequeen/core/engine.dart';
import 'package:chequeen/core/storage.dart';
import 'package:flutter_riverpod/legacy.dart';

final progressServiceProvider = Provider<ProgressService>((ref) {
  throw UnimplementedError('Must be overridden in main');
});

final settingsServiceProvider = Provider<SettingsService>((ref) {
  throw UnimplementedError('Must be overridden in main');
});

final progressRepositoryProvider = ChangeNotifierProvider<ProgressRepository>((
  ref,
) {
  final progressService = ref.watch(progressServiceProvider);
  return ProgressRepository(progressService: progressService);
});

final levelGeneratorProvider = Provider<LevelGenerator>((ref) {
  return LevelGenerator();
});
