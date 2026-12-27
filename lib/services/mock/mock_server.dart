import 'dart:math';

import '../../models/conversation.dart';
import '../../models/message.dart';
import '../../models/search_hit.dart';
import '../../models/user.dart';
import '../chat_api.dart';
import '../http_client.dart';

/// 内置 Mock 后端：内存中模拟"服务端 + MySQL"的行为，
/// 让项目在没有真实后端时也能完整演示（登录、会话、历史分页、搜索、收发消息）。
///
/// 每个登录账号都有独立的数据空间（会话、消息、好友、群聊、昵称），
/// 因此不同账号看到的内容互不影响：退出后重新登录同一账号，
/// 之前删掉的好友、退出的群聊、改过的名字都会保留。
///
/// 与真实后端共用同一套接口契约，接入真实服务时只需 `--dart-define=USE_MOCK=false`。
class MockServer {
  static const String myId = 'u_me';

  final Map<String, _Account> _accounts = <String, _Account>{};
  _Account? _current;

  /// 当前登录账号；未登录时兜底使用 demo 账号，便于页面独立预览与测试。
  _Account get _account =>
      _current ??= _accounts.putIfAbsent('demo', () => _newAccount('demo'));

  User? get me => _current?.me;

  // ---------------------------------------------------------------- 登录

  LoginResult login(String username, String password) {
    if (username.trim().isEmpty || password != '123456') {
      throw const ApiException(401, '用户名或密码不正确（演示密码 123456）');
    }
    final key = username.trim();
    final account = _accounts.putIfAbsent(key, () => _newAccount(key));
    _current = account;
    return LoginResult(token: 'mock-token-$key', user: account.me);
  }

  /// 退出登录：只切换当前账号，账号数据仍保留在内存中。
  void logout() {
    _current = null;
  }

  /// 修改本人昵称，返回更新后的用户。
  User updateMyName(String name) {
    final account = _account;
    account.me = account.me.copyWith(name: name.trim());
    return account.me;
  }

  // ---------------------------------------------------------------- 会话

  List<Conversation> conversations() {
    final account = _account;
    final list = account.conversations.values
        .where((item) => !account.hiddenConversationIds.contains(item.id))
        .toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.lastMessageTime.compareTo(a.lastMessageTime);
    });
    return list;
  }

  Conversation? conversationById(String id) => _account.conversations[id];

  /// 调试用：清空"会话列表"的显示，但保留聊天记录与群聊本身。
  /// 重新打开好友/群聊，或收到新消息时，该会话会回到列表。
  void clearConversationList() {
    final account = _account;
    account.hiddenConversationIds.addAll(account.conversations.keys);
  }

  /// 新建群聊：创建会话、写入成员并返回会话。
  Conversation createGroup({
    required String title,
    required List<String> memberIds,
  }) {
    final account = _account;
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = 'g_new_${now}_${account.groupSeq++}';
    final members = <User>[
      for (final memberId in memberIds)
        account.contacts.firstWhere(
          (user) => user.id == memberId,
          orElse: () => User(id: memberId, name: '好友'),
        ),
    ];
    account.members[id] = members;
    account.history[id] = [];
    account.hiddenConversationIds.remove(id);
    final conversation = Conversation(
      id: id,
      type: ConversationType.group,
      title: title,
      memberCount: members.length + 1, // 含自己
      lastMessage: '',
      lastMessageTime: now,
    );
    account.conversations[id] = conversation;
    return conversation;
  }

  List<User> contactsList() => List.unmodifiable(_account.contacts);

  /// 收藏的好友 id 集合。
  Set<String> favoriteFriendIds() =>
      Set.unmodifiable(_account.favoriteContactIds);

  /// 切换好友收藏状态，返回切换后的状态。
  bool toggleFavoriteFriend(String peerId) {
    final account = _account;
    if (account.favoriteContactIds.remove(peerId)) return false;
    account.favoriteContactIds.add(peerId);
    return true;
  }

  List<Conversation> groups() => _account.conversations.values
      .where((c) => c.type == ConversationType.group)
      .toList();

  Conversation ensurePrivate(String peerId) {
    final account = _account;
    final peer = account.contacts.firstWhere(
      (user) => user.id == peerId,
      orElse: () => User(id: peerId, name: '未知好友'),
    );
    final id = 'pv_$peerId';
    final existing = account.conversations[id];
    if (existing != null) {
      account.hiddenConversationIds.remove(id);
      return existing;
    }
    final conversation = Conversation(
      id: id,
      type: ConversationType.private,
      title: peer.name,
      peerId: peerId,
      online: peer.online,
      lastMessage: '',
      lastMessageTime: 0,
    );
    account.conversations[id] = conversation;
    account.history[id] = [];
    return conversation;
  }

  /// 删除好友：从好友列表移除，同时删除与 TA 的会话和聊天记录。
  void deleteFriend(String peerId) {
    final account = _account;
    account.contacts.removeWhere((user) => user.id == peerId);
    account.favoriteContactIds.remove(peerId);
    final conversationId = 'pv_$peerId';
    account.conversations.remove(conversationId);
    account.history.remove(conversationId);
    account.hiddenConversationIds.remove(conversationId);
  }

  /// 删除群聊：只从当前账号的会话列表中移除，并清空本地聊天记录。
  void deleteGroup(String conversationId) {
    final account = _account;
    account.conversations.remove(conversationId);
    account.history.remove(conversationId);
    account.members.remove(conversationId);
    account.hiddenConversationIds.remove(conversationId);
  }

  MessagePage messages(String conversationId, int? before, int limit) {
    final account = _account;
    // 打开会话即恢复它在列表中的显示（清空后重新进入的场景）。
    account.hiddenConversationIds.remove(conversationId);
    final all = account.history[conversationId] ?? const <Message>[];
    final filtered = before == null
        ? all
        : all.where((m) => m.timestamp < before).toList();
    final page = filtered.take(limit).toList();
    final hasMore = filtered.length > page.length;
    return MessagePage(items: page, hasMore: hasMore);
  }

  List<SearchHit> search(String keyword) {
    final normalized = keyword.trim().toLowerCase();
    if (normalized.isEmpty) return const [];
    final account = _account;
    final hits = <SearchHit>[];
    for (final conversation in account.conversations.values) {
      final messages = account.history[conversation.id] ?? const <Message>[];
      final titleMatched = conversation.title.toLowerCase().contains(normalized);
      var conversationHit = false;
      for (final message in messages) {
        // 支持按聊天内容或群成员昵称搜索。
        final contentMatched = message.content.toLowerCase().contains(
          normalized,
        );
        final senderMatched =
            !message.isMine &&
            message.senderName.toLowerCase().contains(normalized);
        if (!contentMatched && !senderMatched) continue;
        hits.add(
          SearchHit(
            conversationId: conversation.id,
            conversationTitle: conversation.title,
            type: conversation.type,
            messageId: message.id,
            senderName: message.isMine ? '我' : message.senderName,
            content: message.content,
            timestamp: message.timestamp,
          ),
        );
        conversationHit = true;
      }
      // 支持按好友名 / 群名搜索：用该会话最新一条消息作为结果。
      if (titleMatched && !conversationHit && messages.isNotEmpty) {
        final latest = messages.first;
        hits.add(
          SearchHit(
            conversationId: conversation.id,
            conversationTitle: conversation.title,
            type: conversation.type,
            messageId: latest.id,
            senderName: latest.isMine ? '我' : latest.senderName,
            content: latest.content,
            timestamp: latest.timestamp,
          ),
        );
      }
    }
    hits.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return hits.take(50).toList();
  }

  void markRead(String conversationId) {
    final account = _account;
    final conversation = account.conversations[conversationId];
    if (conversation == null || conversation.unreadCount == 0) return;
    account.conversations[conversationId] = conversation.copyWith(
      unreadCount: 0,
    );
  }

  // ---------------------------------------------------------------- 发消息

  /// 保存客户端发来的消息（WebSocket chat.send 落库），返回服务端消息。
  Message saveOutgoing({
    required String conversationId,
    required String clientMsgId,
    required String content,
  }) {
    final account = _account;
    final conversation = account.conversations[conversationId];
    if (conversation == null) {
      throw const ApiException(404, '会话不存在');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final message = Message(
      id: 'srv-$now-${account.messageSeq++}',
      clientMsgId: clientMsgId,
      conversationId: conversationId,
      senderId: myId,
      senderName: account.me.name,
      content: content,
      timestamp: now,
      isMine: true,
    );
    account.history[conversationId]!.insert(0, message);
    account.hiddenConversationIds.remove(conversationId);
    account.conversations[conversationId] = conversation.copyWith(
      lastMessage: content,
      lastMessageTime: now,
    );
    return message;
  }

  /// 演示用：模拟"别人给我发了一条消息"。
  ///
  /// [conversationId] 为空时随机挑一个可见会话；会话列表被清空时
  /// 自动与随机好友建一个私聊，保证按钮始终有效。
  Message? createIncoming({String? conversationId}) {
    final account = _account;
    var targetId = conversationId;
    if (targetId == null || !account.conversations.containsKey(targetId)) {
      final visible = conversations();
      if (visible.isEmpty) {
        if (account.contacts.isEmpty) return null;
        targetId = ensurePrivate(
          account.contacts[account.random.nextInt(account.contacts.length)].id,
        ).id;
      } else {
        targetId = visible[account.random.nextInt(visible.length)].id;
      }
    }
    return account.appendIncoming(targetId);
  }

  /// 模拟对方自动回复（演示"新消息到达"效果）。
  Message? createAutoReply(String conversationId) =>
      createIncoming(conversationId: conversationId);

  _Account _newAccount(String username) {
    final account = _Account(
      me: User(
        id: myId,
        name: username == 'demo' ? '我' : username,
        online: true,
        signature: 'Flutter 期末项目演示账号',
      ),
    );
    account.seed(greetingName: username == 'demo' ? '同学' : username);
    return account;
  }
}

/// 单个账号的数据空间（相当于该用户在 MySQL 里的那部分数据）。
class _Account {
  _Account({required this.me});

  User me;
  final List<User> contacts = [];
  final Map<String, Conversation> conversations = {};
  final Map<String, List<Message>> history = {};
  final Map<String, List<User>> members = {};

  /// 被"清空会话列表"隐藏的会话 id：只从列表隐藏，聊天记录与群聊本身保留。
  final Set<String> hiddenConversationIds = {};

  /// 收藏的好友 id。
  final Set<String> favoriteContactIds = {};

  final Random random = Random();
  int messageSeq = 0;
  int replySeq = 0;
  int groupSeq = 0;

  static const List<String> _replyPool = [
    '收到，我看一下～',
    '好的，那就这么定了。',
    '我这边网络有点慢，稍等哈。',
    '你这个想法不错，方案里可以加上。',
    '演示前我们再对一遍流程。',
    '哈哈哈，确实。',
    '稍后我发你截图。',
  ];

  /// 模拟对方回复：写入历史、更新会话最后消息与未读数。
  Message? appendIncoming(String conversationId) {
    final conversation = conversations[conversationId];
    if (conversation == null) return null;

    final User sender;
    if (conversation.type == ConversationType.group) {
      final groupMembers = members[conversationId] ?? const <User>[];
      if (groupMembers.isEmpty) return null;
      sender = groupMembers[random.nextInt(groupMembers.length)];
    } else {
      sender = contacts.firstWhere(
        (user) => user.id == conversation.peerId,
        orElse: () => const User(id: 'u_unknown', name: '好友'),
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final content = _replyPool[replySeq++ % _replyPool.length];
    final message = Message(
      id: 'srv-$now-${messageSeq++}',
      conversationId: conversationId,
      senderId: sender.id,
      senderName: sender.name,
      content: content,
      timestamp: now,
    );
    history.putIfAbsent(conversationId, () => []).insert(0, message);
    hiddenConversationIds.remove(conversationId);
    conversations[conversationId] = conversation.copyWith(
      lastMessage: content,
      lastMessageTime: now,
      unreadCount: conversation.unreadCount + 1,
    );
    return message;
  }

  // -------------------------------------------------------------- 种子数据

  void seed({required String greetingName}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final minute = 60 * 1000;
    final hour = 60 * minute;
    final day = 24 * hour;

    contacts.addAll(const [
      User(id: 'u_zhangwei', name: '张伟', online: true, signature: '产品经理 / 需求方'),
      User(id: 'u_lixiaoyu', name: '李小雨', online: false, signature: 'UI 设计师'),
      User(id: 'u_wanghao', name: '王浩', online: true, signature: '后端开发'),
      User(id: 'u_chenjing', name: '陈静', online: false, signature: '测试'),
    ]);

    members.addAll(const {
      'g_flutter': [
        User(id: 'u_zhangwei', name: '张伟'),
        User(id: 'u_lixiaoyu', name: '李小雨'),
        User(id: 'u_wanghao', name: '王浩'),
        User(id: 'u_chenjing', name: '陈静'),
      ],
      'g_family': [
        User(id: 'u_mom', name: '妈妈'),
        User(id: 'u_dad', name: '爸爸'),
      ],
    });

    // 私聊会话（首条问候带上当前账号昵称，方便区分不同账号）。
    _addPrivate('u_zhangwei', now - 25 * minute, [
      _msg('u_zhangwei', '张伟', '$greetingName，期末项目你做到哪一步了？', now - 40 * minute, 1),
      _msg(MockServer.myId, '我', '聊天页和消息气泡都做完了，正在接 Rive 动画。', now - 32 * minute, 2),
      _msg('u_zhangwei', '张伟', '好，周五前把演示视频发我一下。', now - 25 * minute, 3),
    ], unread: 0, pinned: true);

    _addPrivate('u_lixiaoyu', now - 3 * hour, [
      _msg('u_lixiaoyu', '李小雨', '气泡圆角和配色我调了一版，你看看？', now - 3 * hour, 4),
      _msg(MockServer.myId, '我', '收到，我觉得绿色再浅一点会更像微信。', now - 2 * hour, 5),
      _msg('u_lixiaoyu', '李小雨', '好，我改完发你。', now - 70 * minute, 6),
    ], unread: 1);

    _addPrivate('u_wanghao', now - 2 * day, [
      _msg('u_wanghao', '王浩', 'WebSocket 鉴权那块我这边已经通了。', now - 2 * day, 7),
      _msg(MockServer.myId, '我', '赞，客户端首帧 auth 也写好了。', now - 2 * day + 5 * minute, 8),
    ], unread: 0);

    _addPrivate('u_chenjing', now - 5 * day, [
      _msg('u_chenjing', '陈静', '记得补一下已读回执的测试用例。', now - 5 * day, 9),
    ], unread: 0);

    // 群聊会话
    _addGroup(
      'g_flutter',
      'Flutter 期末项目组',
      now - 12 * minute,
      [
        _msg('u_wanghao', '王浩', '数据库表我已经按接口契约建好了。', now - 2 * hour, 10),
        _msg('u_lixiaoyu', '李小雨', '登录页的空状态插画我画了三个版本。', now - 50 * minute, 11),
        _msg(MockServer.myId, '我', '先放一个能循环播放的就行。', now - 30 * minute, 12),
        _msg('u_zhangwei', '张伟', '今晚 8 点对一下进度，别迟到。', now - 12 * minute, 13),
      ],
      unread: 3,
      pinned: true,
    );

    _addGroup('g_family', '家人群', now - 1 * day, [
      _msg('u_mom', '妈妈', '周末回来吃饭吗？', now - 1 * day, 14),
      _msg(MockServer.myId, '我', '回，周六下午到家。', now - 1 * day + 10 * minute, 15),
    ], unread: 0);
  }

  Message _msg(
    String senderId,
    String senderName,
    String content,
    int timestamp,
    int seq,
  ) {
    return Message(
      id: 'seed-$seq',
      conversationId: '',
      senderId: senderId,
      senderName: senderName,
      content: content,
      timestamp: timestamp,
      isMine: senderId == MockServer.myId,
    );
  }

  void _addPrivate(
    String peerId,
    int lastTime,
    List<Message> messages, {
    int unread = 0,
    bool pinned = false,
  }) {
    final peer = contacts.firstWhere((user) => user.id == peerId);
    final id = 'pv_$peerId';
    conversations[id] = Conversation(
      id: id,
      type: ConversationType.private,
      title: peer.name,
      peerId: peerId,
      online: peer.online,
      lastMessage: messages.last.content,
      lastMessageTime: lastTime,
      unreadCount: unread,
      pinned: pinned,
    );
    history[id] = [
      for (final message in messages.reversed) message.copyWithId(message.id, id),
    ];
  }

  void _addGroup(
    String id,
    String title,
    int lastTime,
    List<Message> messages, {
    int unread = 0,
    bool pinned = false,
  }) {
    conversations[id] = Conversation(
      id: id,
      type: ConversationType.group,
      title: title,
      memberCount: (members[id]?.length ?? 0) + 1,
      lastMessage: messages.last.content,
      lastMessageTime: lastTime,
      unreadCount: unread,
      pinned: pinned,
    );
    history[id] = [
      for (final message in messages.reversed) message.copyWithId(message.id, id),
    ];
  }
}

extension on Message {
  /// 种子消息需要绑定会话 id。
  Message copyWithId(String id, String conversationId) {
    return Message(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      content: content,
      timestamp: timestamp,
      isMine: isMine,
    );
  }
}
