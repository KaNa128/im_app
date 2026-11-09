/// WebSocket 消息类型常量（与《接口契约表》一致）。
class WsMessageTypes {
  WsMessageTypes._();

  static const String auth = 'auth';
  static const String authOk = 'auth.ok';
  static const String authError = 'auth.error';

  static const String ping = 'ping';
  static const String pong = 'pong';

  static const String chatSend = 'chat.send';
  static const String chatAck = 'chat.ack';
  static const String chatMessage = 'chat.message';

  static const String read = 'chat.read';
  static const String readAck = 'chat.read.ack';

  static const String presence = 'presence';
}

/// WS 信封：{"v":1,"type":"...","id":"...","replyTo":"...","code":0,"ts":...,"data":{}}
class WsEvent {
  const WsEvent({
    required this.type,
    this.id,
    this.replyTo,
    this.code = 0,
    this.message,
    this.ts = 0,
    this.data = const {},
  });

  final String type;
  final String? id;
  final String? replyTo;
  final int code;
  final String? message;
  final int ts;
  final Map<String, dynamic> data;

  bool get isOk => code == 0;

  factory WsEvent.fromJson(Map<String, dynamic> json) {
    return WsEvent(
      type: json['type']?.toString() ?? '',
      id: json['id']?.toString(),
      replyTo: json['replyTo']?.toString(),
      code: (json['code'] as num?)?.toInt() ?? 0,
      message: json['message']?.toString(),
      ts: (json['ts'] as num?)?.toInt() ?? 0,
      data: (json['data'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }

  Map<String, dynamic> toJson() => {
    'v': 1,
    'type': type,
    if (id != null) 'id': id,
    if (replyTo != null) 'replyTo': replyTo,
    if (code != 0) 'code': code,
    if (message != null) 'message': message,
    'ts': ts,
    'data': data,
  };

  factory WsEvent.up(String type, Map<String, dynamic> data, {String? id}) {
    return WsEvent(
      type: type,
      id: id,
      ts: DateTime.now().millisecondsSinceEpoch,
      data: data,
    );
  }
}

/// 连接状态（用于顶部横幅展示）。
enum ConnectionStatus {
  idle,
  connecting,
  connected,
  reconnecting,
  disconnected,
}

extension ConnectionStatusX on ConnectionStatus {
  bool get isReady => this == ConnectionStatus.connected;

  String get label => switch (this) {
    ConnectionStatus.idle => '未连接',
    ConnectionStatus.connecting => '正在连接…',
    ConnectionStatus.connected => '已连接',
    ConnectionStatus.reconnecting => '连接已断开，正在重连…',
    ConnectionStatus.disconnected => '网络已断开',
  };
}
