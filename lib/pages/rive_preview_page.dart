import 'package:flutter/material.dart';

import '../config/rive_assets.dart';
import '../theme/app_theme.dart';
import '../widgets/rive_animation_slot.dart';

/// Rive 动画预览页：主动查看项目里两个 Rive 动画的实际效果。
///
/// - 空状态插画：加载后持续播放（isEmpty = true）
/// - 发送微交互：点击按钮触发一次 `send`
///
/// 未放入 .riv 时，对应区域显示虚线占位框，不影响其它内容。
class RivePreviewPage extends StatefulWidget {
  const RivePreviewPage({super.key});

  @override
  State<RivePreviewPage> createState() => _RivePreviewPageState();
}

class _RivePreviewPageState extends State<RivePreviewPage> {
  RiveAnimationHandle? _sendHandle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rive 动画预览')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '这里可以直接查看 assets/rive/ 下的动画效果，'
              '无需等到登录、会话为空等特定场景。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 16),
          _section(
            title: '空状态插画 · empty_state.riv',
            subtitle: '状态机 ${RiveAssets.emptyMachine} · isEmpty = true',
            child: RiveAnimationSlot(
              assetPath: RiveAssets.emptyState,
              placeholderLabel: 'empty_state.riv',
              stateMachineName: RiveAssets.emptyMachine,
              initialBooleans: const {RiveAssets.emptyIsEmpty: true},
              width: 200,
              height: 200,
            ),
          ),
          const SizedBox(height: 12),
          _section(
            title: '发送微交互 · send_burst.riv',
            subtitle:
                '状态机 ${RiveAssets.sendMachine} · trigger: ${RiveAssets.sendTrigger}',
            child: Column(
              children: [
                RiveAnimationSlot(
                  assetPath: RiveAssets.sendBurst,
                  placeholderLabel: 'send_burst.riv',
                  stateMachineName: RiveAssets.sendMachine,
                  width: 96,
                  height: 96,
                  onReady: (handle) => _sendHandle = handle,
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () =>
                      _sendHandle?.fireTrigger(RiveAssets.sendTrigger),
                  icon: const Icon(Icons.send, size: 16),
                  label: const Text('播放发送动画'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
