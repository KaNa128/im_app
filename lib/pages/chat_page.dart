import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../models/user.dart';
import '../models/ws_event.dart';
import '../state/auth_controller.dart';
import '../state/chat_session.dart';
import '../state/conversation_controller.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../utils/time_format.dart';
import '../widgets/connection_banner.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_composer.dart';
import '../widgets/send_flight_overlay.dart';

/// 聊天页：私聊 / 群聊复用（历史分页、乐观发送、失败重发、已读上报、Rive 发送微交互）。
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.conversation});

  final Conversation conversation;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  late final ChatSession _session;
  final ScrollController _scrollController = ScrollController();

  /// 发送动画遮罩层（同一时刻只保留一个）。
  OverlayEntry? _flightEntry;

  @override
  void initState() {
    super.initState();
    final me =
        ref.read(authControllerProvider).user ??
        const User(id: 'u_me', name: '我');
    _session = ChatSession(
      repository: ref.read(chatRepositoryProvider),
      conversation: widget.conversation,
      me: me,
    )..addListener(_onSessionChanged);
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _session.loadInitial();
      if (!mounted) return;
      await ref
          .read(conversationControllerProvider.notifier)
          .markRead(widget.conversation.id);
    });
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 120) {
      _session.loadMore();
    }
  }

  /// 点击发送后插入全屏遮罩层，全屏播放 `send_burst.riv`。
  void _playSendAnimation() {
    if (_flightEntry != null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => SendFlightOverlay(
        onFinished: () {
          entry.remove();
          if (identical(_flightEntry, entry)) _flightEntry = null;
        },
      ),
    );
    _flightEntry = entry;
    Overlay.of(context).insert(entry);
  }

  Future<void> _send(String text) async {
    _playSendAnimation();
    await _session.send(text);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _flightEntry?.remove();
    _flightEntry = null;
    _session.removeListener(_onSessionChanged);
    _session.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(connectionControllerProvider);
    final conversation = widget.conversation;
    final subtitle = conversation.type == ConversationType.group
        ? '群聊 · ${conversation.memberCount} 人'
        : (conversation.online ? '在线' : '离线');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              conversation.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // 名字统一加粗，与会话列表、群聊昵称保持一致。
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          ConnectionBanner(status: status),
          Expanded(child: _buildMessageList()),
          MessageComposer(
            enabled: status.isReady,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList() {
    if (_session.loading && _session.messages.isEmpty) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
    }
    if (_session.error != null && _session.messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _session.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _session.loadInitial,
                child: const Text('重新加载'),
              ),
            ],
          ),
        ),
      );
    }
    if (_session.messages.isEmpty) {
      return const Center(
        child: Text(
          '还没有聊天记录，发条消息打个招呼吧',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      );
    }

    final messages = _session.messages;
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: messages.length + 1,
      itemBuilder: (context, index) {
        if (index == messages.length) {
          if (_session.loadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          if (!_session.hasMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  '没有更多消息了',
                  style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
                ),
              ),
            );
          }
          return const SizedBox(height: 8);
        }

        final message = messages[index];
        final previousTimestamp = index + 1 < messages.length
            ? messages[index + 1].timestamp
            : 0;

        return Column(
          children: [
            if (TimeFormat.needDivider(previousTimestamp, message.timestamp))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  TimeFormat.messageDivider(message.timestamp),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            MessageBubble(
              message: message,
              conversationType: widget.conversation.type,
              onRetry: message.status == MessageStatus.failed
                  ? () => _session.retry(message)
                  : null,
            ),
          ],
        );
      },
    );
  }
}
