import 'dart:async';

import 'package:flutter/material.dart';

import '../config/rive_assets.dart';
import 'rive_animation_slot.dart';

/// 发送动画遮罩层：铺满全屏，全屏播放 `send_burst.riv`。
///
/// 由 `Overlay` 插入，覆盖包括 AppBar 在内的整个窗口；
/// 播放 [duration] 后自动淡出并回调 [onFinished]（由调用方移除 OverlayEntry）。
class SendFlightOverlay extends StatefulWidget {
  const SendFlightOverlay({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 450),
  });

  final VoidCallback onFinished;

  /// 遮罩层总展示时长（含末尾淡出）。当前动画时长约 0.3s，
  /// 450ms = 动画 + 淡出，播完立刻收尾，不留空白等待。
  final Duration duration;

  @override
  State<SendFlightOverlay> createState() => _SendFlightOverlayState();
}

class _SendFlightOverlayState extends State<SendFlightOverlay> {
  static const Duration _fadeDuration = Duration(milliseconds: 220);

  /// Rive 首次解码耗时较长（实测 ~700ms），期间先显示遮罩、不播放；
  /// 就绪后稍等一帧再触发，避免动画在首帧可见前就播完。
  static const Duration _firstFrameDelay = Duration(milliseconds: 120);

  /// 兜底：Rive 迟迟未就绪时也要结束，避免遮罩卡住界面。
  static const Duration _loadTimeout = Duration(seconds: 5);

  RiveAnimationHandle? _handle;
  bool _started = false;
  bool _fading = false;
  Timer? _fadeTimer;
  Timer? _endTimer;
  Timer? _watchdog;

  @override
  void initState() {
    super.initState();
    _watchdog = Timer(_loadTimeout, _finish);
  }

  /// Rive 就绪：先触发动画，再按 [SendFlightOverlay.duration] 计时淡出。
  void _beginPlay() {
    if (_started) return;
    _started = true;
    _watchdog?.cancel();
    _handle?.fireTrigger(RiveAssets.sendTrigger);

    final fadeDelay = widget.duration - _fadeDuration;
    _fadeTimer = Timer(fadeDelay.isNegative ? Duration.zero : fadeDelay, () {
      if (mounted) setState(() => _fading = true);
    });
    _endTimer = Timer(widget.duration, _finish);
  }

  void _finish() {
    if (!mounted) return;
    widget.onFinished();
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _fadeTimer?.cancel();
    _endTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 遮罩层拦截所有点击，避免播放期间误触下方界面。
    return AbsorbPointer(
      child: AnimatedOpacity(
        opacity: _fading ? 0 : 1,
        duration: _fadeDuration,
        child: ColoredBox(
          // 不透明深色底：Android 上 rive_native 输出的画板区域不带 alpha
          // （实测为不透明深灰），底色与其保持一致才能让两端观感统一。
          color: const Color(0xFF262626),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // 统一使用 contain：rive.Fit.cover 在窄高（竖屏）尺寸下
              // 实测渲染不出内容，因此竖屏也走 contain，动画居中缩放。
              return SizedBox(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                child: RiveAnimationSlot(
                  assetPath: RiveAssets.sendBurst,
                  placeholderLabel: 'send_burst.riv',
                  stateMachineName: RiveAssets.sendMachine,
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  fit: BoxFit.contain,
                  onReady: (handle) {
                    _handle = handle;
                    Timer(_firstFrameDelay, _beginPlay);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
