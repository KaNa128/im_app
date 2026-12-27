import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';
import '../models/ws_event.dart';

/// WebSocket 客户端接口：真实实现 [RealWsClient] 与演示实现 MockWsClient 共用。
abstract class WsClient {
  /// 服务端下行事件流。
  Stream<WsEvent> get events;

  /// 连接状态流（供顶部横幅展示）。
  Stream<ConnectionStatus> get statusStream;

  ConnectionStatus get status;

  /// 建立连接并发送首帧 auth（跨端统一，Web 端无法自定义连接头）。
  Future<void> connect({required String url, required String token});

  /// 发送上行事件；未连接时直接丢弃（由上层标记发送失败）。
  void send(WsEvent event);

  /// 主动断开（退出登录时调用，不触发自动重连）。
  Future<void> disconnect();

  void dispose();
}

/// 基于官方 `web_socket_channel` 的真实实现：
/// 首帧鉴权、25s 应用层心跳、指数退避自动重连。
class RealWsClient implements WsClient {
  RealWsClient();

  final StreamController<WsEvent> _events = StreamController<WsEvent>.broadcast();
  final StreamController<ConnectionStatus> _statusStream =
      StreamController<ConnectionStatus>.broadcast();

  ConnectionStatus _status = ConnectionStatus.idle;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;

  int _attempt = 0;
  bool _closedByUser = false;
  String? _url;
  String? _token;
  DateTime _lastPong = DateTime.now();

  static const List<int> _backoffSeconds = [1, 2, 4, 8, 16, 30];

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
    _url = url;
    _token = token;
    _closedByUser = false;
    _attempt = 0;
    _reconnectTimer?.cancel();
    await _open();
  }

  Future<void> _open() async {
    if (_closedByUser || _url == null) return;
    _setStatus(
      _attempt == 0 ? ConnectionStatus.connecting : ConnectionStatus.reconnecting,
    );

    try {
      final channel = WebSocketChannel.connect(Uri.parse(_url!));
      await channel.ready.timeout(const Duration(seconds: 8));
      if (_closedByUser) {
        await channel.sink.close();
        return;
      }

      _channel = channel;
      _subscription = channel.stream.listen(
        _onData,
        onError: (_) => _handleDrop(),
        onDone: _handleDrop,
        cancelOnError: false,
      );

      // 首帧鉴权。
      send(
        WsEvent(
          type: WsMessageTypes.auth,
          ts: DateTime.now().millisecondsSinceEpoch,
          data: {'token': _token},
        ),
      );
      _lastPong = DateTime.now();
      _startHeartbeat();
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _onData(dynamic raw) {
    if (raw is! String) return;
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      json = decoded.cast<String, dynamic>();
    } catch (_) {
      return;
    }

    final event = WsEvent.fromJson(json);
    switch (event.type) {
      case WsMessageTypes.authOk:
        _attempt = 0;
        _setStatus(ConnectionStatus.connected);
      case WsMessageTypes.authError:
        _closedByUser = true;
        _setStatus(ConnectionStatus.disconnected);
      case WsMessageTypes.pong:
        _lastPong = DateTime.now();
      default:
        break;
    }

    if (!_events.isClosed) _events.add(event);
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(AppConfig.heartbeatInterval, (_) {
      if (_status != ConnectionStatus.connected) return;
      // 连续 3 个心跳周期（25×3 = 75 秒）都没有 pong → 认为连接已死，主动重连。
      final silentFor = DateTime.now().difference(_lastPong);
      if (silentFor > AppConfig.heartbeatInterval * 3) {
        _handleDrop();
        return;
      }
      send(
        WsEvent(
          type: WsMessageTypes.ping,
          ts: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
  }

  void _handleDrop() {
    if (_closedByUser) return;
    _heartbeatTimer?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_closedByUser) return;
    _reconnectTimer?.cancel();
    final delay = _backoffSeconds[_attempt.clamp(0, _backoffSeconds.length - 1)];
    _attempt++;
    _setStatus(ConnectionStatus.reconnecting);
    _reconnectTimer = Timer(Duration(seconds: delay), _open);
  }

  @override
  void send(WsEvent event) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(jsonEncode(event.toJson()));
    } catch (_) {
      // 忽略单次写入失败，由连接状态与重连逻辑兜底。
    }
  }

  @override
  Future<void> disconnect() async {
    _closedByUser = true;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
    _setStatus(ConnectionStatus.disconnected);
  }

  @override
  void dispose() {
    _closedByUser = true;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _events.close();
    _statusStream.close();
  }
}
