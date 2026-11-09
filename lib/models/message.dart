/// 消息状态（仅客户端展示用）。
enum MessageStatus {
  /// 本地已发出，等待服务端 ack。
  sending,

  /// 服务端已确认。
  sent,

  /// 发送失败（可点重发）。
  failed,
}

/// 单条聊天消息。字段与《接口契约表》一致。
class Message {
  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.timestamp,
    this.clientMsgId,
    this.status = MessageStatus.sent,
    this.isMine = false,
  });

  /// 服务端消息 id；本地乐观消息先使用客户端 id。
  final String id;

  /// 客户端生成的消息 id，用于关联服务端 ack / 幂等。
  final String? clientMsgId;

  final String conversationId;
  final String senderId;
  final String senderName;
  final String content;

  /// UTC 毫秒。
  final int timestamp;

  final MessageStatus status;
  final bool isMine;

  Message copyWith({
    String? id,
    MessageStatus? status,
    int? timestamp,
    String? senderName,
  }) {
    return Message(
      id: id ?? this.id,
      clientMsgId: clientMsgId,
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName ?? this.senderName,
      content: content,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      isMine: isMine,
    );
  }

  factory Message.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    final senderId = json['senderId']?.toString() ?? '';
    return Message(
      id: json['id']?.toString() ?? '',
      clientMsgId: json['clientMsgId']?.toString(),
      conversationId: json['conversationId']?.toString() ?? '',
      senderId: senderId,
      senderName: json['senderName']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
      status: MessageStatus.values.firstWhere(
        (value) => value.name == json['status'],
        orElse: () => MessageStatus.sent,
      ),
      isMine: currentUserId != null && senderId == currentUserId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'clientMsgId': clientMsgId,
    'conversationId': conversationId,
    'senderId': senderId,
    'senderName': senderName,
    'content': content,
    'timestamp': timestamp,
    'status': status.name,
  };

  /// 以当前登录用户视角重建消息（用于服务端返回数据的 isMine 判定）。
  Message asViewedBy(String? currentUserId) {
    return Message(
      id: id,
      clientMsgId: clientMsgId,
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      content: content,
      timestamp: timestamp,
      status: status,
      isMine: currentUserId != null && senderId == currentUserId,
    );
  }
}
