import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/ws_event.dart';
import '../state/auth_controller.dart';
import '../state/conversation_controller.dart';
import '../state/notification_controller.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/background_picker_dialog.dart';
import '../widgets/message_bubble.dart';
import 'chat_page.dart';
import 'login_page.dart';
import 'manage_chats_page.dart';
import 'new_chat_sheet.dart';
import 'rive_preview_page.dart';

/// 个人页：用户信息、好友/群聊入口、关于、退出登录。
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  Future<void> _openPicker(BuildContext context, WidgetRef ref) async {
    final conversation = await showNewChatSheet(context);
    if (conversation == null || !context.mounted) return;
    // 新建群聊或重新打开被清空的会话时，让它回到消息列表。
    ref.read(conversationControllerProvider.notifier).upsert(conversation);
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
    // 通知栏属于上一个账号，退出时一并清掉。
    ref.read(notificationControllerProvider.notifier).dismissAll();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  /// 演示调试：清空会话列表的显示（保留聊天记录与群聊），
  /// 用于查看会话列表的空状态插画。
  Future<void> _clearConversations(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空会话列表'),
        content: const Text(
          '只会清空消息页的会话列表显示，聊天记录与群聊都会保留。\n'
          '重新打开好友或群聊，该会话会回到列表。确定继续吗？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    ref.read(mockServerProvider).clearConversationList();
    await ref.read(conversationControllerProvider.notifier).load();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已清空会话列表，聊天记录与群聊仍在')),
    );
  }

  /// 修改本人昵称：屏幕居中的输入弹窗。
  Future<void> _editName(
    BuildContext context,
    WidgetRef ref,
    String currentName,
  ) async {
    var draft = currentName;
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('修改名字'),
        content: TextFormField(
          initialValue: currentName,
          autofocus: true,
          maxLength: 16,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            hintText: '请输入新的昵称',
            counterText: '',
          ),
          onChanged: (value) => draft = value,
          onFieldSubmitted: (value) =>
              Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(draft.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (name == null) return;
    if (name.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('名字不能为空')),
      );
      return;
    }
    final ok = await ref.read(authControllerProvider.notifier).updateName(name);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '名字已修改为「$name」' : '修改失败，请重试')),
    );
  }

  void _showAbout(BuildContext context) {    showDialog<void>(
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
              leading: const Icon(Icons.edit_outlined, size: 20),
              title: const Text('修改名字', style: TextStyle(fontSize: 15)),
              subtitle: Text(
                '当前昵称：${user?.name ?? '未登录'}',
                style: const TextStyle(fontSize: 11),
              ),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _editName(context, ref, user?.name ?? ''),
            ),
            const Divider(height: 0.6, indent: 52),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline, size: 20),
              title: const Text('发起聊天', style: TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _openPicker(context, ref),
            ),
            const Divider(height: 0.6, indent: 52),
            ListTile(
              leading: const Icon(Icons.people_outline, size: 20),
              title: const Text(
                '好友与群聊管理',
                style: TextStyle(fontSize: 15),
              ),
              subtitle: const Text(
                '可删除好友或删除群聊',
                style: TextStyle(fontSize: 11),
              ),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ManageChatsPage(),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          _group([
            ListTile(
              leading: const Icon(Icons.palette_outlined, size: 20),
              title: const Text('聊天背景', style: TextStyle(fontSize: 15)),
              subtitle: const Text(
                '三张壁纸任选，居中预览',
                style: TextStyle(fontSize: 11),
              ),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => showBackgroundPicker(context),
            ),
            const Divider(height: 0.6, indent: 52),
            ListTile(
              leading: const Icon(Icons.animation_outlined, size: 20),
              title: const Text('Rive 动画预览', style: TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RivePreviewPage(),
                ),
              ),
            ),
            const Divider(height: 0.6, indent: 52),
            ListTile(
              leading: const Icon(Icons.info_outline, size: 20),
              title: const Text('关于', style: TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _showAbout(context),
            ),
          ]),
          if (AppConfig.useMock) ...[
            const SizedBox(height: 10),
            _group([
              ListTile(
                leading: const Icon(
                  Icons.cleaning_services_outlined,
                  size: 20,
                  color: AppColors.danger,
                ),
                title: const Text(
                  '清空会话列表（调试）',
                  style: TextStyle(fontSize: 15, color: AppColors.danger),
                ),
                subtitle: const Text(
                  '只清列表显示，聊天记录与群聊保留',
                  style: TextStyle(fontSize: 11),
                ),
                onTap: () => _clearConversations(context, ref),
              ),
            ]),
          ],
          const SizedBox(height: 10),
          _group([
            ListTile(
              leading: const Icon(
                Icons.logout,
                size: 20,
                color: AppColors.danger,
              ),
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
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _group(List<Widget> children) {
    return Material(
      color: Colors.white,
      child: Column(children: children),
    );
  }
}
