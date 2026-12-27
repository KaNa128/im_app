import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_config.dart';
import 'pages/login_page.dart';
import 'state/appearance_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/app_background.dart';

class ImApp extends ConsumerWidget {
  const ImApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preset = ref.watch(appearanceControllerProvider);
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightFor(preset),
      builder: (context, child) =>
          AppBackground(child: child ?? const SizedBox.shrink()),
      home: const LoginPage(),
    );
  }
}
