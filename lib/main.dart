import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Rive 原生运行时初始化：失败也不能阻塞 App 启动
  // （RiveAnimationSlot 会自动降级为占位框）。
  try {
    await rive.RiveNative.init();
  } catch (error) {
    debugPrint('[main] RiveNative.init 失败，将使用占位动画：$error');
  }

  runApp(const ProviderScope(child: ImApp()));
}
