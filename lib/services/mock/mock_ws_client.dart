import 'dart:async';

import '../../models/ws_event.dart';
import '../ws_client.dart';
import 'mock_server.dart';

/// 演示版 WebSocket：模拟服务端鉴权、chat.send 的 ack、对方自动回复。
///
/// 页面代码完全感知不到它与真实 WS 的差别（同样经过 [ChatRepository])。
class MockWsClient implements WsClient {
  MockWsClient(this._server);

  final MockServer _server;
  final StreamController<WsEvent> _events = StreamController<WsEvent>.broadcast();
  final StreamController<ConnectionStatus> _statusStream =
      StreamController<ConnectionStatus>.broadcast();
  final List<Timer> _timers = [];

  ConnectionStatus _status = ConnectionStatus.idle;
  final int _seq = 0;
  bool _disposed = false;

  @override
  Stream<WsEvent> get events => _events.stream;

  @override
  Stream<ConnectionStatus> get statusStream => _statusStream.stream;

  @override
  ConnectionStatus get status => _status;

  void _setStatus(ConnectionStatus value) {
    _status = value;
    if (!_statusStream.isClosed) _statusStream.add(value);
  }

  @override
  Future<void> connect({required String url, required String token}) async {
    _setStatus(ConnectionStatus.connecting);
    _later(const Duration(milliseconds: 250), () {
      _setStatus(ConnectionStatus.connected);
      _emit(
        WsEvent(
          type: WsMessageTypes.authOk,
          ts: DateTime.now().millisecondsSinceEpoch,
          data: {
            'userId': MockServer.myId,
            'userName': _server.me?.name ?? '我',
            'serverTime': DateTime.now().millisecondsSinceEpoch,
          },
        ),
      );
    });
  }

  @override
  void send(WsEvent event) {
    if (_disposed) return;
    switch (event.type) {
      case WsMessageTypes.auth:
        // 鉴权由 connect 的回调统一返回 auth.ok。
        break;
      case WsMessageTypes.ping:
        _emit(
          WsEvent(
            type: WsMessageTypes.pong,
            ts: DateTime.now().millisecondsSinceEpoch,
            data: {'serverTime': DateTime.now().millisecondsSinceEpoch},
          ),
        );
      case WsMessageTypes.chatSend:
        _handleChatSend(event);
      case WsMessageTypes.read:
        final conversationId = event.data['conversationId']?.toString() ?? '';
        _server.markRead(conversationId);
        _emit(
          WsEvent(
            type: WsMessageTypes.readAck,
            replyTo: event.id,
            ts: DateTime.now().millisecondsSinceEpoch,
            data: {'conversationId': conversationId},
          ),
        );
      default:
        break;
    }
  }

  void _handleChatSend(WsEvent event) {
    final conversationId = event.data['conversationId']?.toString() ?? '';
    final clientMsgId = event.data['clientMsgId']?.toString() ?? 'c-$_seq';
    final content = event.data['content']?.toString() ?? '';

    // 300ms 后回 ack（相当于服务端落库成功）。
    _later(const Duration(milliseconds: 300), () {
      try {
        final message = _server.saveOutgoing(
          conversationId: conversationId,
          clientMsgId: clientMsgId,
          content: content,
        );
        _emit(
          WsEvent(
            type: WsMessageTypes.chatAck,
            replyTo: event.id,
            ts: DateTime.now().millisecondsSinceEpoch,
            data: {
              'conversationId': conversationId,
              'clientMsgId': clientMsgId,
              'message': message.toJson(),
            },
          ),
        );
      } catch (_) {
        _emit(
          WsEvent(
            type: WsMessageTypes.chatAck,
            replyTo: event.id,
            code: 404,
            message: '会话不存在',
            ts: DateTime.now().millisecondsSinceEpoch,
            data: {'clientMsgId': clientMsgId},
          ),
        );
      }
    });

    // 1.6s 后模拟对方回复（演示"新消息到达"）。
    _later(const Duration(milliseconds: 1600), () {
      final reply = _server.createAutoReply(conversationId);
      if (reply == null) return;
      _emit(
        WsEvent(
          type: WsMessageTypes.chatMessage,
          ts: DateTime.now().millisecondsSinceEpoch,
          data: {
            'conversationId': conversationId,
            'message': reply.toJson(),
          },
        ),
      );
    });
  }

  void _emit(WsEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  void _later(Duration delay, void Function() action) {
    late final Timer timer;
    timer = Timer(delay, () {
      _timers.remove(timer);
      if (!_disposed) action();
    });
    _timers.add(timer);
  }

  @override
  Future<void> disconnect() async {
    _cancelTimers();
    _setStatus(ConnectionStatus.disconnected);
  }

  void _cancelTimers() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelTimers();
    _events.close();
    _statusStream.close();
  }
}
