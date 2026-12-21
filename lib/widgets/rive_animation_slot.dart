import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:rive/rive.dart' as rive;

/// Rive 动画控制句柄：由 [RiveAnimationSlot] 在加载成功后通过 `onReady` 回传，
/// 外部用它按名称触发状态机输入。
class RiveAnimationHandle {
  RiveAnimationHandle(this._controller, this._viewModel);

  final rive.RiveWidgetController _controller;

  /// 新版 Rive 文件把输入放在 ViewModel（Data Binding）里时的绑定实例。
  final rive.ViewModelInstance? _viewModel;

  bool _disposed = false;

  bool get isDisposed => _disposed;

  /// 触发 Trigger（一次性动画）。
  ///
  /// 先按传统状态机输入查找；找不到再回落到 ViewModel 触发器，
  /// 兼容 Rive 新版 Data Binding 导出的文件。
  void fireTrigger(String name) {
    if (_disposed) return;
    // rive 0.14 中 StateMachine 的 SM 输入 API 标记为 deprecated（仍可用）。
    // ignore: deprecated_member_use
    final input = _controller.stateMachine.trigger(name);
    if (input != null) {
      input.fire();
      return;
    }
    _viewModel?.trigger(name)?.trigger();
  }

  /// 设置 Boolean 输入（例如 isEmpty）。
  void setBoolean(String name, bool value) {
    if (_disposed) return;
    // ignore: deprecated_member_use
    final input = _controller.stateMachine.boolean(name);
    if (input != null) {
      input.value = value;
      return;
    }
    _viewModel?.boolean(name)?.value = value;
  }

  /// 设置 Number 输入（例如 progress）。
  void setNumber(String name, double value) {
    if (_disposed) return;
    // ignore: deprecated_member_use
    final input = _controller.stateMachine.number(name);
    if (input != null) {
      input.value = value;
      return;
    }
    _viewModel?.number(name)?.value = value;
  }

  void _markDisposed() {
    _disposed = true;
  }
}

/// 统一的 Rive 动画插槽。
///
/// 行为约定（关键）：
/// - `.riv` 存在 → 真实播放，并按状态机名与输入名驱动；
/// - `.riv` 不存在 / 解码失败 / 状态机名不匹配 → 显示占位框，
///   **不崩溃、不阻塞 App**。
///
/// 用户把动画文件放入 `assets/rive/` 后，无需修改任何代码即可生效。
class RiveAnimationSlot extends StatefulWidget {
  const RiveAnimationSlot({
    super.key,
    required this.assetPath,
    required this.placeholderLabel,
    this.stateMachineName,
    this.initialBooleans = const {},
    this.initialNumbers = const {},
    this.width = 96,
    this.height = 96,
    this.fit = BoxFit.contain,
    this.onReady,
  });

  /// 例：`assets/rive/login_bot.riv`
  final String assetPath;

  /// 占位框提示文案（会显示"Rive 动画占位："前缀）。
  final String placeholderLabel;

  /// 状态机名称；为空时使用默认状态机。
  final String? stateMachineName;

  /// 初始 Boolean 输入值。
  final Map<String, bool> initialBooleans;

  /// 初始 Number 输入值。
  final Map<String, double> initialNumbers;

  final double width;
  final double height;
  final BoxFit fit;

  /// 加载成功回调，用于外部保留句柄、触发 Trigger。
  final ValueChanged<RiveAnimationHandle>? onReady;

  @override
  State<RiveAnimationSlot> createState() => _RiveAnimationSlotState();
}

enum _SlotStatus { loading, ready, missing, failed }

class _RiveAnimationSlotState extends State<RiveAnimationSlot> {
  _SlotStatus _status = _SlotStatus.loading;
  String? _errorText;
  RiveAnimationHandle? _handle;
  rive.RiveWidgetController? _controller;
  rive.File? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // 先检查资源是否存在：文件缺失时 rootBundle.load 会抛异常。
      final data = await rootBundle.load(widget.assetPath);
      if (!mounted) return;

      final file = await rive.File.decode(
        data.buffer.asUint8List(),
        riveFactory: rive.Factory.rive,
      );
      if (file == null) {
        _setStatus(_SlotStatus.missing, '解码失败');
        return;
      }
      if (!mounted) {
        file.dispose();
        return;
      }

      final controller = rive.RiveWidgetController(
        file,
        stateMachineSelector: widget.stateMachineName == null
            ? const rive.StateMachineDefault()
            : rive.StateMachineSelector.byName(widget.stateMachineName!),
      );

      // 新版 .riv 可能把输入放在 ViewModel 里：能绑定就绑定，
      // 没有 ViewModel 的文件会抛异常，忽略即可（继续用 SM 输入）。
      rive.ViewModelInstance? viewModel;
      try {
        viewModel = controller.dataBind(const rive.AutoBind());
      } catch (error) {
        if (kDebugMode) {
          debugPrint('[RiveAnimationSlot] ${widget.assetPath} 无 ViewModel：$error');
        }
      }

      final handle = RiveAnimationHandle(controller, viewModel);
      for (final entry in widget.initialBooleans.entries) {
        handle.setBoolean(entry.key, entry.value);
      }
      for (final entry in widget.initialNumbers.entries) {
        handle.setNumber(entry.key, entry.value);
      }

      _file = file;
      _controller = controller;
      _handle = handle;
      if (!mounted) {
        _disposeRive();
        return;
      }
      setState(() => _status = _SlotStatus.ready);
      // onReady 属于外部回调，不能让它抛异常把已成功的加载标记为失败。
      try {
        widget.onReady?.call(handle);
      } catch (error) {
        if (kDebugMode) {
          debugPrint('[RiveAnimationSlot] ${widget.assetPath} onReady 异常：$error');
        }
      }
    } on FlutterError {
      // 资源不在 bundle 中（用户尚未放入 .riv）。
      _setStatus(_SlotStatus.missing, '资源不存在');
    } catch (error) {
      // 解码失败 / 状态机不存在 / RiveNative 未初始化等。
      _setStatus(_SlotStatus.failed, '$error');
    }
  }

  void _setStatus(_SlotStatus status, [String? error]) {
    if (!mounted) return;
    setState(() {
      _status = status;
      _errorText = error;
    });
    if (kDebugMode && error != null) {
      debugPrint('[RiveAnimationSlot] ${widget.assetPath} → $error');
    }
  }

  rive.Fit get _riveFit {
    switch (widget.fit) {
      case BoxFit.contain:
        return rive.Fit.contain;
      case BoxFit.cover:
        return rive.Fit.cover;
      case BoxFit.fill:
        return rive.Fit.fill;
      case BoxFit.fitWidth:
        return rive.Fit.fitWidth;
      case BoxFit.fitHeight:
        return rive.Fit.fitHeight;
      case BoxFit.none:
        return rive.Fit.none;
      case BoxFit.scaleDown:
        return rive.Fit.scaleDown;
    }
  }

  void _disposeRive() {
    _handle?._markDisposed();
    _handle = null;
    _controller?.dispose();
    _controller = null;
    _file?.dispose();
    _file = null;
  }

  @override
  void dispose() {
    _disposeRive();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_status == _SlotStatus.ready && _controller != null) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: rive.RiveWidget(
          controller: _controller!,
          fit: _riveFit,
          alignment: Alignment.center,
        ),
      );
    }

    final isMissing = _status == _SlotStatus.missing;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: CustomPaint(
        painter: _DashedBorderPainter(color: const Color(0xFFC9C9C9)),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_status == _SlotStatus.loading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(
                    Icons.animation_outlined,
                    size: 20,
                    color: Color(0xFF9E9E9E),
                  ),
                if (widget.width >= 64) ...[
                  const SizedBox(height: 4),
                  Text(
                    isMissing
                        ? 'Rive 动画占位：请将 ${widget.placeholderLabel} 放入 assets/rive/'
                        : 'Rive 动画占位：${widget.placeholderLabel}'
                            '${_errorText == null ? '' : '\n$_errorText'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      color: Color(0xFF8A8A8A),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const dash = 5.0;
    const gap = 4.0;
    final rect = Offset.zero & size;

    void drawDashedLine(Offset from, Offset to) {
      final total = (to - from).distance;
      final direction = (to - from) / total;
      var drawn = 0.0;
      while (drawn < total) {
        final end = (drawn + dash) > total ? total : drawn + dash;
        canvas.drawLine(
          from + direction * drawn,
          from + direction * end,
          paint,
        );
        drawn = end + gap;
      }
    }

    drawDashedLine(rect.topLeft, rect.topRight);
    drawDashedLine(rect.topRight, rect.bottomRight);
    drawDashedLine(rect.bottomRight, rect.bottomLeft);
    drawDashedLine(rect.bottomLeft, rect.topLeft);
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
