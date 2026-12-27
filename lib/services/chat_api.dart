import '../config/api_endpoints.dart';
import '../config/app_config.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../models/search_hit.dart';
import '../models/user.dart';
import 'http_client.dart';

/// 登录结果。
class LoginResult {
  const LoginResult({required this.token, required this.user});

  final String token;
  final User user;
}

/// 历史消息分页结果（items 按时间倒序，最新在前）。
class MessagePage {
  const MessagePage({required this.items, required this.hasMore});

  final List<Message> items;
  final bool hasMore;
}

/// 聊天数据接口（全部通过 HTTP，客户端不直连 MySQL）。
///
/// 真实实现 [HttpChatApi] 与演示实现 MockChatApi 共用本接口，
/// 因此接入真实后端时页面代码零改动。
abstract class ChatApi {
  /// 登录后由 Repository 注入 token（用于 Authorization 头）。
  void setToken(String? token);

  /// POST /api/login
  Future<LoginResult> login(String username, String password);

  /// GET /api/conversations
  Future<List<Conversation>> fetchConversations();

  /// GET /api/messages?conversationId=&before=&limit=
  Future<MessagePage> fetchMessages({
    required String conversationId,
    int? before,
    int limit = AppConfig.pageSize,
  });

  /// GET /api/messages/search?keyword=
  Future<List<SearchHit>> searchMessages(String keyword);

  /// GET /api/contacts
  Future<List<User>> fetchContacts();

  /// GET /api/groups
  Future<List<Conversation>> fetchGroups();

  /// POST /api/groups：新建群聊。
  Future<Conversation> createGroup({
    required String title,
    required List<String> memberIds,
  });

  /// POST /api/conversations/private
  Future<Conversation> ensurePrivateConversation(String peerId);

  /// POST /api/conversations/{id}/read
  Future<void> markRead(String conversationId);

  /// POST /api/profile/name：修改本人昵称，返回更新后的用户。
  Future<User> updateProfileName(String name);

  /// POST /api/contacts/{peerId}/delete：删除好友（同时清空与 TA 的聊天记录）。
  Future<void> deleteFriend(String peerId);

  /// POST /api/groups/{id}/delete：删除（退出）群聊。
  Future<void> deleteGroup(String conversationId);

  /// GET /api/contacts/favorites：收藏的好友 id。
  Future<Set<String>> fetchFavoriteFriendIds();

  /// POST /api/contacts/{peerId}/favorite：切换收藏，返回切换后的状态。
  Future<bool> toggleFavoriteFriend(String peerId);
}

/// 真实后端实现（服务端需按《接口契约表》返回 `{code, message, data}`）。
class HttpChatApi implements ChatApi {
  HttpChatApi({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  @override
  void setToken(String? token) => _client.token = token;

  @override
  Future<LoginResult> login(String username, String password) async {
    final data = await _client.post(
      ApiEndpoints.login,
      body: {'username': username, 'password': password},
    );
    final map = (data as Map).cast<String, dynamic>();
    final token = map['token']?.toString() ?? '';
    final user = User.fromJson((map['user'] as Map).cast<String, dynamic>());
    _client.token = token;
    return LoginResult(token: token, user: user);
  }

  @override
  Future<List<Conversation>> fetchConversations() async {
    final data = await _client.get(ApiEndpoints.conversations);
    return _listOfMap(data)
        .map(Conversation.fromJson)
        .toList(growable: false);
  }

  @override
  Future<MessagePage> fetchMessages({
    required String conversationId,
    int? before,
    int limit = AppConfig.pageSize,
  }) async {
    final data = await _client.get(
      ApiEndpoints.messages,
      query: {
        'conversationId': conversationId,
        if (before != null) 'before': '$before',
        'limit': '$limit',
      },
    );
    if (data is List) {
      final items = _listOfMap(data)
          .map((json) => Message.fromJson(json))
          .toList(growable: false);
      return MessagePage(items: items, hasMore: items.length >= limit);
    }
    final map = (data as Map).cast<String, dynamic>();
    final items = _listOfMap(map['items'])
        .map((json) => Message.fromJson(json))
        .toList(growable: false);
    return MessagePage(items: items, hasMore: map['hasMore'] == true);
  }

  @override
  Future<List<SearchHit>> searchMessages(String keyword) async {
    final data = await _client.get(
      ApiEndpoints.messageSearch,
      query: {'keyword': keyword},
    );
    return _listOfMap(data).map(SearchHit.fromJson).toList(growable: false);
  }

  @override
  Future<List<User>> fetchContacts() async {
    final data = await _client.get(ApiEndpoints.contacts);
    return _listOfMap(data).map(User.fromJson).toList(growable: false);
  }

  @override
  Future<List<Conversation>> fetchGroups() async {
    final data = await _client.get(ApiEndpoints.groups);
    return _listOfMap(data).map(Conversation.fromJson).toList(growable: false);
  }

  @override
  Future<Conversation> createGroup({
    required String title,
    required List<String> memberIds,
  }) async {
    final data = await _client.post(
      ApiEndpoints.groups,
      body: {'title': title, 'memberIds': memberIds},
    );
    return Conversation.fromJson((data as Map).cast<String, dynamic>());
  }

  @override
  Future<Conversation> ensurePrivateConversation(String peerId) async {    final data = await _client.post(
      ApiEndpoints.privateConversation,
      body: {'peerId': peerId},
    );
    return Conversation.fromJson((data as Map).cast<String, dynamic>());
  }

  @override
  Future<void> markRead(String conversationId) async {
    await _client.post(ApiEndpoints.conversationRead(conversationId));
  }

  @override
  Future<User> updateProfileName(String name) async {
    final data = await _client.post(
      ApiEndpoints.profileName,
      body: {'name': name},
    );
    return User.fromJson((data as Map).cast<String, dynamic>());
  }

  @override
  Future<void> deleteFriend(String peerId) async {
    await _client.post(ApiEndpoints.contactDelete(peerId));
  }

  @override
  Future<void> deleteGroup(String conversationId) async {
    await _client.post(ApiEndpoints.groupDelete(conversationId));
  }

  @override
  Future<Set<String>> fetchFavoriteFriendIds() async {
    final data = await _client.get(ApiEndpoints.favoriteContacts);
    if (data is List) {
      return data.map((item) => item.toString()).toSet();
    }
    final map = (data as Map).cast<String, dynamic>();
    return _listOfMap(map['items'])
        .map((json) => json['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  @override
  Future<bool> toggleFavoriteFriend(String peerId) async {
    final data = await _client.post(
      ApiEndpoints.contactFavorite(peerId),
    );
    if (data is Map && data['favorite'] is bool) {
      return data['favorite'] as bool;
    }
    return true;
  }

  List<Map<String, dynamic>> _listOfMap(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => item.cast<String, dynamic>())
          .toList(growable: false);
    }
    if (data is Map && data['items'] is List) {
      return _listOfMap(data['items']);
    }
    return const [];
  }
}
