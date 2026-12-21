import '../../models/conversation.dart';
import '../../models/search_hit.dart';
import '../../models/user.dart';
import '../chat_api.dart';
import 'mock_server.dart';

/// 演示版 [ChatApi]：数据来自内存 [MockServer]，接口契约与真实后端一致。
class MockChatApi implements ChatApi {
  MockChatApi(this._server);

  final MockServer _server;

  @override
  void setToken(String? token) {
    // Mock 模式不校验 token。
  }

  @override
  Future<LoginResult> login(String username, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    return _server.login(username, password);
  }

  @override
  Future<List<Conversation>> fetchConversations() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return _server.conversations();
  }

  @override
  Future<MessagePage> fetchMessages({
    required String conversationId,
    int? before,
    int limit = 20,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return _server.messages(conversationId, before, limit);
  }

  @override
  Future<List<SearchHit>> searchMessages(String keyword) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _server.search(keyword);
  }

  @override
  Future<List<User>> fetchContacts() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return _server.contactsList();
  }

  @override
  Future<List<Conversation>> fetchGroups() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return _server.groups();
  }

  @override
  Future<Conversation> createGroup({
    required String title,
    required List<String> memberIds,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 260));
    return _server.createGroup(title: title, memberIds: memberIds);
  }

  @override
  Future<Conversation> ensurePrivateConversation(String peerId) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return _server.ensurePrivate(peerId);
  }

  @override
  Future<void> markRead(String conversationId) async {
    _server.markRead(conversationId);
  }
}
