import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../models/user.dart';
import '../services/chat_repository.dart';

/// 单个会话的聊天页状态：历史分页、乐观发送、ack 回填、实时接收、失败重发。
class ChatSession extends ChangeNotifier {
  ChatSession({
    required ChatRepository repository,
    required this.conversation,
    required this.me,
  }) : _repository = repository {
    _subscription = repository.incomingMessages.listen(_onIncoming);
  }

  final ChatRepository _repository;
  final Conversation conversation;
  final User me;

  StreamSubscription<Message>? _subscription;

  /// 消息按时间倒序（最新在前），配合 ListView(reverse: true)。
  final List<Message> _messages = [];

  bool loading = true;
  bool loadingMore = false;
  bool hasMore = false;
  String? error;

  List<Message> get messages => List.unmodifiable(_messages);

  Future<void> loadInitial() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final page = await _repository.fetchMessages(
        conversationId: conversation.id,
      );
      _messages
        ..clear()
        ..addAll(page.items);
      hasMore = page.hasMore;
      loading = false;
      notifyListeners();
      _repository.markRead(conversation.id);
    } catch (err) {
      loading = false;
      error = '聊天记录加载失败：$err';
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (!hasMore || loadingMore || _messages.isEmpty) return;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await _repository.fetchMessages(
        conversationId: conversation.id,
        before: _messages.last.timestamp,
      );
      for (final message in page.items) {
        if (_messages.any((item) => item.id == message.id)) continue;
        _messages.add(message);
      }
      hasMore = page.hasMore;
    } catch (_) {
      // 加载更多失败时保留现状，用户可再次上拉。
    } finally {
      loadingMore = false;
      notifyListeners();
    }
  }

  /// 发送消息（乐观插入 → 等待 ack → 回填状态）。
  Future<void> send(String rawContent) async {
    final content = rawContent.trim();
    if (content.isEmpty) return;

    final clientMsgId = 'c-${DateTime.now().microsecondsSinceEpoch}';
    final optimistic = Message(
      id: clientMsgId,
      clientMsgId: clientMsgId,
      conversationId: conversation.id,
      senderId: me.id,
      senderName: me.name,
      content: content,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      status: MessageStatus.sending,
      isMine: true,
    );
    _messages.insert(0, optimistic);
    notifyListeners();

    await _deliver(optimistic);
  }

  /// 点击失败气泡重发。
  Future<void> retry(Message message) async {
    final clientMsgId = message.clientMsgId;
    if (clientMsgId == null) return;
    _setStatus(clientMsgId, MessageStatus.sending);
    await _deliver(message);
  }

  Future<void> _deliver(Message message) async {
    final clientMsgId = message.clientMsgId;
    if (clientMsgId == null) return;
    try {
      final acked = await _repository.sendMessage(
        conversationId: conversation.id,
        content: message.content,
        clientMsgId: clientMsgId,
      );
      _replace(clientMsgId, acked);
      _repository.markRead(conversation.id);
    } catch (_) {
      _setStatus(clientMsgId, MessageStatus.failed);
    }
  }

  void _replace(String clientMsgId, Message acked) {
    final index = _messages.indexWhere(
      (message) => message.clientMsgId == clientMsgId,
    );
    if (index < 0) {
      _messages.insert(0, acked.asViewedBy(me.id));
    } else {
      _messages[index] = acked.asViewedBy(me.id);
    }
    notifyListeners();
  }

  void _setStatus(String clientMsgId, MessageStatus status) {
    final index = _messages.indexWhere(
      (message) => message.clientMsgId == clientMsgId,
    );
    if (index < 0) return;
    _messages[index] = _messages[index].copyWith(status: status);
    notifyListeners();
  }

  void _onIncoming(Message message) {
    if (message.conversationId != conversation.id) return;
    // 与自己已存在的消息去重（ack 后 clientMsgId 相同）。
    final duplicated = _messages.any(
      (item) =>
          item.id == message.id ||
          (message.clientMsgId != null &&
              item.clientMsgId == message.clientMsgId),
    );
    if (duplicated) return;
    _messages.insert(0, message.asViewedBy(me.id));
    notifyListeners();
    _repository.markRead(conversation.id);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
