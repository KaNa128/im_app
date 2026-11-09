import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/ws_event.dart';
import '../state/auth_controller.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/message_bubble.dart';
import 'chat_page.dart';
import 'login_page.dart';
import 'new_chat_sheet.dart';

/// 个人页：用户信息、好友/群聊入口、关于、退出登录。
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  Future<void> _openPicker(BuildContext context) async {
    final conversation = await showNewChatSheet(context);
    if (conversation == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(conversation: conversation),
      ),
    );
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('退出后将断开 WebSocket 连接，确定退出吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(authControllerProvider.notifier).logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  void _showAbout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('关于${AppConfig.appName}'),
        content: const Text(
          '课程期末项目 · 类微信即时通信 App\n\n'
          '• 客户端：Flutter（Windows / Android）\n'
          '• 实时通信：web_socket_channel（WS 首帧鉴权 + 心跳 + 重连）\n'
          '• 查询接口：HTTP（登录 / 历史分页 / 搜索 / 会话列表）\n'
          '• 服务端数据：MySQL（客户端不直连数据库）\n'
          '• 动画：Rive（占位槽位已接入，放入 .riv 即生效）\n\n'
          '当前模式：${AppConfig.useMock ? '演示模式（内置 Mock 后端）' : '真实后端'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final status = ref.watch(connectionControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('个人页')),
      body: ListView(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
            child: Row(
              children: [
                const AvatarBadge(name: '我', size: 68, isMine: true),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? '未登录',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        user?.signature ?? 'Flutter 即时通信演示账号',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: status.isReady
                              ? const Color(0xFFE8F8EE)
                              : const Color(0xFFFFF2F2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          status.label,
                          style: TextStyle(
                            fontSize: 11,
                            color: status.isReady
                                ? AppColors.primary
                                : AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _group([
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline, size: 20),
              title: const Text('发起聊天', style: TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _openPicker(context),
            ),
            const Divider(height: 0.6, indent: 52),
            ListTile(
              leading: const Icon(Icons.people_outline, size: 20),
              title: const Text('好友与群聊', style: TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _openPicker(context),
            ),
          ]),
          const SizedBox(height: 10),
          _group([
            ListTile(
              leading: const Icon(Icons.info_outline, size: 20),
              title: const Text('关于', style: TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _showAbout(context),
            ),
          ]),
          const SizedBox(height: 10),
          _group([
            ListTile(
              leading: const Icon(Icons.logout, size: 20, color: AppColors.danger),
              title: const Text(
                '退出登录',
                style: TextStyle(fontSize: 15, color: AppColors.danger),
              ),
              onTap: () => _logout(context, ref),
            ),
          ]),
          const SizedBox(height: 30),
          Center(
            child: Text(
              '${AppConfig.appName} v1.0.0 · 课程期末项目',
              style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _group(List<Widget> children) {
    return Container(color: Colors.white, child: Column(children: children));
  }
}
