import 'package:flutter/material.dart';

import '../models/conversation.dart';
import '../theme/app_theme.dart';
import '../utils/time_format.dart';

/// 会话列表行：头像 + 标题 + 最后消息 + 时间 + 未读角标。
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.onTap,
  });

  final Conversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isGroup = conversation.type == ConversationType.group;
    return InkWell(
      onTap: onTap,
      child: Container(
        // 半透明白：壁纸透出来一点，同时保证文字可读。
        color: Colors.white.withValues(alpha: 0.86),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                _ConversationAvatar(
                  title: conversation.title,
                  isGroup: isGroup,
                  online: conversation.online,
                ),
                if (conversation.unreadCount > 0)
                  Positioned(
                    top: -4,
                    left: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(minWidth: 17),
                      decoration: BoxDecoration(
                        color: AppColors.unreadBadge,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        conversation.unreadCount > 99
                            ? '99+'
                            : '${conversation.unreadCount}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (conversation.pinned) ...[
                        const Icon(
                          Icons.push_pin,
                          size: 13,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Expanded(
                        child: Text(
                          conversation.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            // 所有名字统一加粗，避免中英文混排时字重不一致。
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        TimeFormat.conversationTime(conversation.lastMessageTime),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    conversation.lastMessage.isEmpty
                        ? '暂无消息'
                        : conversation.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: conversation.unreadCount > 0
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationAvatar extends StatelessWidget {
  const _ConversationAvatar({
    required this.title,
    required this.isGroup,
    required this.online,
  });

  final String title;
  final bool isGroup;
  final bool online;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 46,
      height: 46,
      child: Stack(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFE8E8E8),
              borderRadius: BorderRadius.circular(isGroup ? 6 : 4),
            ),
            clipBehavior: Clip.antiAlias,
            child: isGroup
                ? _GroupAvatar(title: title)
                : Center(
                    child: Text(
                      title.isEmpty ? '?' : title.substring(0, 1),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6B6B6B),
                      ),
                    ),
                  ),
          ),
          if (!isGroup && online)
            Positioned(
              right: 1,
              bottom: 1,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupAvatar extends StatelessWidget {
  const _GroupAvatar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFEDEDED),
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(child: _tile(0, title)),
                const SizedBox(width: 3),
                Expanded(child: _tile(1, '')),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Row(
              children: [
                Expanded(child: _tile(2, '')),
                const SizedBox(width: 3),
                Expanded(child: _tile(3, '')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(int index, String label) {
    return Container(
      decoration: BoxDecoration(
        color: Color(0xFFD5D5D5).withValues(alpha: 0.62 + index * 0.08),
        borderRadius: BorderRadius.circular(2),
      ),
      alignment: Alignment.center,
      child: label.isEmpty
          ? null
          : Text(
              label.substring(0, 1),
              style: const TextStyle(
                fontSize: 9,
                color: Color(0xFF6B6B6B),
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}
