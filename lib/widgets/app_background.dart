import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/appearance_controller.dart';

/// 全局壁纸层：铺在当前选中的背景图之上，页面 Scaffold 透明透出它。
class AppBackground extends ConsumerWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preset = ref.watch(appearanceControllerProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(preset.asset, fit: BoxFit.cover, gaplessPlayback: true),
        // 浅色蒙层：降低花纹对比，保证文字可读。
        ColoredBox(color: Colors.white.withValues(alpha: 0.10)),
        child,
      ],
    );
  }
}
