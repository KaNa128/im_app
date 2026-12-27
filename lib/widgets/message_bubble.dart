import 'package:flutter/material.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../theme/app_theme.dart';
import '../utils/time_format.dart';

/// 消息气泡：我方绿色右侧 / 对方白色左侧；群聊显示昵称；失败可点重发。
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.conversationType,
    this.onRetry,
  });

  final Message message;
  final ConversationType conversationType;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    final showSenderName =
        !isMine && conversationType == ConversationType.group;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisAlignment: isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMine) ...[
            AvatarBadge(name: message.senderName),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isMine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (showSenderName)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      message.senderName,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.68,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: isMine
                          ? AppColors.bubbleMine
                          : AppColors.bubbleOther,
                      borderRadius: BorderRadius.circular(8),
                      border: isMine
                          ? null
                          : Border.all(color: const Color(0xFFE7E7E7), width: 0.6),
                    ),
                    child: Text(
                      message.content,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.35,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      TimeFormat.bubbleTime(message.timestamp),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textTertiary,
                      ),
                    ),
                    if (isMine) ...[
                      const SizedBox(width: 6),
                      _StatusIcon(status: message.status, onRetry: onRetry),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (isMine) ...[
            const SizedBox(width: 8),
            AvatarBadge(name: '我', isMine: true),
          ],
        ],
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.status, this.onRetry});

  final MessageStatus status;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case MessageStatus.sending:
        return const SizedBox(
          width: 11,
          height: 11,
          child: CircularProgressIndicator(strokeWidth: 1.4),
        );
      case MessageStatus.sent:
        return const Icon(Icons.check, size: 12, color: AppColors.textTertiary);
      case MessageStatus.failed:
        return InkWell(
          onTap: onRetry,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error, size: 13, color: AppColors.danger),
              SizedBox(width: 3),
              Text(
                '重发',
                style: TextStyle(fontSize: 11, color: AppColors.danger),
              ),
            ],
          ),
        );
    }
  }
}

/// 圆形首字头像。
class AvatarBadge extends StatelessWidget {
  const AvatarBadge({
    super.key,
    required this.name,
    this.size = 38,
    this.isMine = false,
  });

  final String name;
  final double size;
  final bool isMine;

  static const List<Color> _palette = [
    Color(0xFF5B8FF9),
    Color(0xFF61DDAA),
    Color(0xFFF6BD16),
    Color(0xFF7262FD),
    Color(0xFF78D3F8),
    Color(0xFF9661BC),
    Color(0xFFF6903D),
    Color(0xFF008685),
  ];

  @override
  Widget build(BuildContext context) {
    if (isMine) {
      return CircleAvatar(
        radius: size / 2,
        backgroundColor: AppColors.primary,
        child: Icon(Icons.person, size: size * 0.55, color: Colors.white),
      );
    }
    final color = _palette[name.hashCode.abs() % _palette.length];
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: color,
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
