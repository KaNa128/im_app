import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import 'conversation_controller.dart';
import 'providers.dart';

/// 一条"收到新消息"通知（通知栏展示用）。
class MessageNotification {
  const MessageNotification({
    required this.conversationId,
    required this.title,
    required this.senderName,
    required this.content,
    required this.timestamp,
    required this.type,
  });

  final String conversationId;
  final String title;
  final String senderName;
  final String content;
  final int timestamp;
  final ConversationType type;
}

/// 通知栏状态：监听实时消息流，缓存最近的通知，供顶部横幅展示。
class NotificationController extends Notifier<List<MessageNotification>> {
  static const int _maxItems = 20;

  @override
  List<MessageNotification> build() {
    final repository = ref.read(chatRepositoryProvider);
    final subscription = repository.incomingMessages.listen(_onIncoming);
    ref.onDispose(subscription.cancel);
    return const [];
  }

  void _onIncoming(Message message) {
    final conversations = ref.read(conversationControllerProvider).conversations;
    var title = message.senderName;
    var type = ConversationType.private;
    for (final conversation in conversations) {
      if (conversation.id != message.conversationId) continue;
      title = conversation.title;
      type = conversation.type;
      break;
    }

    state = [
      MessageNotification(
        conversationId: message.conversationId,
        title: title,
        senderName: message.senderName,
        content: message.content,
        timestamp: message.timestamp,
        type: type,
      ),
      ...state,
    ].take(_maxItems).toList();
  }

  /// 全部标记为已看（关闭通知栏 / 打开其中一条会话）。
  void dismissAll() {
    if (state.isEmpty) return;
    state = const [];
  }

  void dismissConversation(String conversationId) {
    if (state.isEmpty) return;
    state = state
        .where((item) => item.conversationId != conversationId)
        .toList();
  }
}

final notificationControllerProvider =
    NotifierProvider<NotificationController, List<MessageNotification>>(
      NotificationController.new,
    );
