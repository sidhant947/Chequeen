import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chequeen/core/storage.dart';
import 'package:chequeen/core/theme.dart';
import 'package:chequeen/core/providers.dart';
import 'package:chequeen/features/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final progressService = ProgressService();
  await progressService.init();

  final settingsService = SettingsService();
  await settingsService.init();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent),
  );

  runApp(
    ProviderScope(
      overrides: [
        progressServiceProvider.overrideWithValue(progressService),
        settingsServiceProvider.overrideWithValue(settingsService),
      ],
      child: const ChequeenApp(),
    ),
  );
}

class ChequeenApp extends StatelessWidget {
  const ChequeenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chequeen',
      theme: AppTheme.obsidian,
      builder: (context, child) => ColoredBox(
        color: AppColors.bg,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: child!,
          ),
        ),
      ),
      home: const HomeView(),
      debugShowCheckedModeBanner: false,
    );
  }
}
