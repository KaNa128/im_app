import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../state/notification_controller.dart';
import '../theme/app_theme.dart';
import '../utils/time_format.dart';

/// 顶部通知栏：有未看的新消息时出现，显示最新一条并可一键进入会话。
class NotificationBar extends ConsumerWidget {
  const NotificationBar({super.key, required this.onOpen});

  /// 点击"查看"或横幅主体时回调（传入要打开的会话通知）。
  final ValueChanged<MessageNotification> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(notificationControllerProvider);
    final latest = items.isEmpty ? null : items.first;

    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: latest == null
          ? const SizedBox(width: double.infinity)
          : Material(
              color: Colors.white,
              child: InkWell(
                onTap: () => onOpen(latest),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.divider, width: 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      _BellBadge(count: items.length),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  '新消息通知',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.danger,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  TimeFormat.conversationTime(latest.timestamp),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              latest.type == ConversationType.group
                                  ? '${latest.title} · ${latest.senderName}：${latest.content}'
                                  : '${latest.title}：${latest.content}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => onOpen(latest),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('查看', style: TextStyle(fontSize: 13)),
                      ),
                      IconButton(
                        tooltip: '收起通知',
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                        color: AppColors.textTertiary,
                        icon: const Icon(Icons.close),
                        onPressed: () => ref
                            .read(notificationControllerProvider.notifier)
                            .dismissAll(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// 左侧铃铛 + 未看条数（红色角标在左上角）。
class _BellBadge extends StatelessWidget {
  const _BellBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0F0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.notifications_active_outlined,
              size: 19,
              color: AppColors.danger,
            ),
          ),
          if (count > 0)
            Positioned(
              top: -5,
              left: -5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 16),
                decoration: BoxDecoration(
                  color: AppColors.unreadBadge,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 1),
                ),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
