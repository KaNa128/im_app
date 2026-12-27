import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';

/// 当前背景主题（内存态，切换后整个 App 立即生效）。
class AppearanceController extends Notifier<AppBackgroundPreset> {
  @override
  AppBackgroundPreset build() => AppBackgroundPreset.heart;

  void select(AppBackgroundPreset preset) {
    state = preset;
  }
}

final appearanceControllerProvider =
    NotifierProvider<AppearanceController, AppBackgroundPreset>(
      AppearanceController.new,
    );
