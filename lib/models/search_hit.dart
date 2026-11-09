import 'conversation.dart';

/// 服务端聊天记录搜索结果条目。
class SearchHit {
  const SearchHit({
    required this.conversationId,
    required this.conversationTitle,
    required this.type,
    required this.messageId,
    required this.senderName,
    required this.content,
    required this.timestamp,
  });

  final String conversationId;
  final String conversationTitle;
  final ConversationType type;
  final String messageId;
  final String senderName;
  final String content;

  /// UTC 毫秒。
  final int timestamp;

  factory SearchHit.fromJson(Map<String, dynamic> json) {
    return SearchHit(
      conversationId: json['conversationId']?.toString() ?? '',
      conversationTitle: json['conversationTitle']?.toString() ?? '',
      type: ConversationTypeX.fromWire(json['type']?.toString()),
      messageId: json['messageId']?.toString() ?? '',
      senderName: json['senderName']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'conversationId': conversationId,
    'conversationTitle': conversationTitle,
    'type': type.wireValue,
    'messageId': messageId,
    'senderName': senderName,
    'content': content,
    'timestamp': timestamp,
  };
}
