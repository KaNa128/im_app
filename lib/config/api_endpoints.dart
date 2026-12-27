/// HTTP 接口路径常量（客户端只通过这些接口访问服务端 MySQL 数据）。
class ApiEndpoints {
  ApiEndpoints._();

  /// POST 登录。
  static const String login = '/api/login';

  /// GET 会话列表（私聊 + 群聊）。
  static const String conversations = '/api/conversations';

  /// GET 历史消息分页：/api/messages?conversationId=&before=&limit=
  static const String messages = '/api/messages';

  /// GET 关键词搜索聊天记录：/api/messages/search?keyword=
  static const String messageSearch = '/api/messages/search';

  /// GET 好友列表。
  static const String contacts = '/api/contacts';

  /// GET 群聊列表；POST 新建群聊：body {"title": "...", "memberIds": [...]}
  static const String groups = '/api/groups';

  /// POST 创建/获取私聊会话：body {"peerId": "..."}
  static const String privateConversation = '/api/conversations/private';

  /// POST 标记会话已读：/api/conversations/{id}/read
  static String conversationRead(String conversationId) =>
      '/api/conversations/$conversationId/read';

  /// POST 修改昵称：body {"name": "..."}
  static const String profileName = '/api/profile/name';

  /// POST 删除好友：/api/contacts/{peerId}/delete
  static String contactDelete(String peerId) => '/api/contacts/$peerId/delete';

  /// GET 收藏好友 id：/api/contacts/favorites
  static const String favoriteContacts = '/api/contacts/favorites';

  /// POST 切换好友收藏：/api/contacts/{peerId}/favorite
  static String contactFavorite(String peerId) =>
      '/api/contacts/$peerId/favorite';

  /// POST 删除（退出）群聊：/api/groups/{id}/delete
  static String groupDelete(String conversationId) =>
      '/api/groups/$conversationId/delete';
}
