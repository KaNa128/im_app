import 'dart:async';

import '../config/app_config.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../models/search_hit.dart';
import '../models/user.dart';
import '../models/ws_event.dart';
import 'chat_api.dart';
import 'http_client.dart';
import 'ws_client.dart';

/// 数据聚合层：把 HTTP 拉取与 WebSocket 推送合并，向上层暴露简单 API。
///
/// - HTTP：登录、会话列表、历史分页、搜索、好友/群列表；
/// - WebSocket：鉴权、实时消息、发送 ack、已读回执。
class ChatRepository {
  ChatRepository({required this.api, required this.ws});

  final ChatApi api;
  final WsClient ws;

  final StreamController<Message> _incoming =
      StreamController<Message>.broadcast();
  final Map<String, Completer<Message>> _pending = {};

  StreamSubscription<WsEvent>? _subscription;
  User? me;
  String? token;

  /// 实时收到的新消息（已去重前的原始流）。
  Stream<Message> get incomingMessages => _incoming.stream;

  Stream<ConnectionStatus> get connectionStatus => ws.statusStream;

  ConnectionStatus get status => ws.status;

  // ---------------------------------------------------------------- 登录 / 连接

  Future<LoginResult> login(String username, String password) async {
    final result = await api.login(username, password);
    token = result.token;
    me = result.user;
    api.setToken(result.token);
    return result;
  }

  Future<void> connect() async {
    final currentToken = token;
    if (currentToken == null) {
      throw StateError('尚未登录，无法建立 WebSocket 连接');
    }
    _subscription ??= ws.events.listen(_onWsEvent);
    await ws.connect(url: AppConfig.wsUrl, token: currentToken);
  }

  Future<void> logout() async {
    await ws.disconnect();
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('已退出登录'));
      }
    }
    _pending.clear();
    me = null;
    token = null;
    api.setToken(null);
  }

  // ---------------------------------------------------------------- HTTP

  Future<List<Conversation>> fetchConversations() => api.fetchConversations();

  Future<MessagePage> fetchMessages({
    required String conversationId,
    int? before,
    int limit = AppConfig.pageSize,
  }) async {
    final page = await api.fetchMessages(
      conversationId: conversationId,
      before: before,
      limit: limit,
    );
    return MessagePage(
      items: page.items.map((message) => message.asViewedBy(me?.id)).toList(),
      hasMore: page.hasMore,
    );
  }

  Future<List<SearchHit>> searchMessages(String keyword) =>
      api.searchMessages(keyword);

  Future<List<User>> fetchContacts() => api.fetchContacts();

  Future<List<Conversation>> fetchGroups() => api.fetchGroups();

  Future<Conversation> createGroup({
    required String title,
    required List<String> memberIds,
  }) => api.createGroup(title: title, memberIds: memberIds);

  Future<Conversation> ensurePrivateConversation(String peerId) =>
      api.ensurePrivateConversation(peerId);

  Future<void> markRead(String conversationId) async {
    await api.markRead(conversationId);
    ws.send(
      WsEvent(
        type: WsMessageTypes.read,
        ts: DateTime.now().millisecondsSinceEpoch,
        data: {'conversationId': conversationId},
      ),
    );
  }

  /// 修改本人昵称，并同步 Repository 内的用户信息。
  Future<User> updateProfileName(String name) async {
    final user = await api.updateProfileName(name);
    me = user;
    return user;
  }

  Future<void> deleteFriend(String peerId) => api.deleteFriend(peerId);

  Future<void> deleteGroup(String conversationId) =>
      api.deleteGroup(conversationId);

  /// 收藏的好友 id。
  Future<Set<String>> fetchFavoriteFriendIds() => api.fetchFavoriteFriendIds();

  /// 切换好友收藏状态，返回切换后的状态。
  Future<bool> toggleFavoriteFriend(String peerId) =>
      api.toggleFavoriteFriend(peerId);

  // ---------------------------------------------------------------- 发送

  /// 发送文本消息，等待服务端 ack。
  ///
  /// 失败/超时会抛出异常，由 ChatSession 把气泡标记为 failed。
  Future<Message> sendMessage({
    required String conversationId,
    required String content,
    required String clientMsgId,
  }) {
    if (ws.status != ConnectionStatus.connected) {
      return Future.error(StateError('当前未连接服务器'));
    }

    final completer = Completer<Message>();
    _pending[clientMsgId] = completer;

    ws.send(
      WsEvent.up(
        WsMessageTypes.chatSend,
        {
          'conversationId': conversationId,
          'clientMsgId': clientMsgId,
          'content': content,
        },
        id: clientMsgId,
      ),
    );

    return completer.future.timeout(
      AppConfig.sendTimeout,
      onTimeout: () {
        _pending.remove(clientMsgId);
        throw TimeoutException('发送超时，请重试');
      },
    );
  }

  // ---------------------------------------------------------------- WS 事件

  void _onWsEvent(WsEvent event) {
    switch (event.type) {
      case WsMessageTypes.chatAck:
        _handleAck(event);
      case WsMessageTypes.chatMessage:
        _handleIncoming(event);
      default:
        break;
    }
  }

  void _handleAck(WsEvent event) {
    final clientMsgId = event.data['clientMsgId']?.toString();
    if (clientMsgId == null) return;
    final completer = _pending.remove(clientMsgId);
    if (completer == null || completer.isCompleted) return;

    if (!event.isOk) {
      completer.completeError(ApiException(event.code, event.message ?? '发送失败'));
      return;
    }
    final raw = event.data['message'];
    if (raw is Map) {
      completer.complete(
        Message.fromJson(raw.cast<String, dynamic>(), currentUserId: me?.id),
      );
    } else {
      completer.completeError(const ApiException(500, '服务端未返回消息体'));
    }
  }

  void _handleIncoming(WsEvent event) {
    final raw = event.data['message'];
    if (raw is! Map) return;
    final message = Message.fromJson(
      raw.cast<String, dynamic>(),
      currentUserId: me?.id,
    );
    if (!message.isMine && !_incoming.isClosed) {
      _incoming.add(message);
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _incoming.close();
  }
}
