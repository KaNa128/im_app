/// 会话类型：私聊 / 群聊。
enum ConversationType { private, group }

extension ConversationTypeX on ConversationType {
  String get wireValue => name;

  String get label => this == ConversationType.group ? '群聊' : '私聊';

  static ConversationType fromWire(String? value) {
    return value == 'group' ? ConversationType.group : ConversationType.private;
  }
}

/// 会话（好友私聊 + 群聊统一模型）。
class Conversation {
  const Conversation({
    required this.id,
    required this.type,
    required this.title,
    this.peerId,
    this.memberCount = 2,
    this.lastMessage = '',
    this.lastMessageTime = 0,
    this.unreadCount = 0,
    this.pinned = false,
    this.online = false,
  });

  final String id;
  final ConversationType type;
  final String title;

  /// 私聊对方 id（群聊为 null）。
  final String? peerId;

  /// 群成员数（私聊固定 2）。
  final int memberCount;

  final String lastMessage;

  /// UTC 毫秒。
  final int lastMessageTime;

  final int unreadCount;
  final bool pinned;
  final bool online;

  String get initial => title.isEmpty ? '?' : title.substring(0, 1);

  /// 会话列表右侧时间展示（今天 HH:mm / 昨天 / 周几 / 日期）。
  Conversation copyWith({
    String? title,
    String? lastMessage,
    int? lastMessageTime,
    int? unreadCount,
    bool? pinned,
    bool? online,
    int? memberCount,
  }) {
    return Conversation(
      id: id,
      type: type,
      title: title ?? this.title,
      peerId: peerId,
      memberCount: memberCount ?? this.memberCount,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      unreadCount: unreadCount ?? this.unreadCount,
      pinned: pinned ?? this.pinned,
      online: online ?? this.online,
    );
  }

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id']?.toString() ?? '',
      type: ConversationTypeX.fromWire(json['type']?.toString()),
      title: json['title']?.toString() ?? '',
      peerId: json['peerId']?.toString(),
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 2,
      lastMessage: json['lastMessage']?.toString() ?? '',
      lastMessageTime: (json['lastMessageTime'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      pinned: json['pinned'] == true,
      online: json['online'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.wireValue,
    'title': title,
    'peerId': peerId,
    'memberCount': memberCount,
    'lastMessage': lastMessage,
    'lastMessageTime': lastMessageTime,
    'unreadCount': unreadCount,
    'pinned': pinned,
    'online': online,
  };
}
