import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../models/search_hit.dart';
import '../services/chat_repository.dart';
import '../services/http_client.dart';
import 'providers.dart';

/// 会话列表页状态（含顶部搜索）。
class ConversationState {
  const ConversationState({
    this.conversations = const [],
    this.loading = true,
    this.error,
    this.keyword = '',
    this.searchResults = const [],
    this.searching = false,
  });

  final List<Conversation> conversations;
  final bool loading;
  final String? error;

  final String keyword;
  final List<SearchHit> searchResults;
  final bool searching;

  bool get isSearchMode => keyword.trim().isNotEmpty;

  ConversationState copyWith({
    List<Conversation>? conversations,
    bool? loading,
    String? error,
    bool clearError = false,
    String? keyword,
    List<SearchHit>? searchResults,
    bool? searching,
  }) {
    return ConversationState(
      conversations: conversations ?? this.conversations,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      keyword: keyword ?? this.keyword,
      searchResults: searchResults ?? this.searchResults,
      searching: searching ?? this.searching,
    );
  }
}

class ConversationController extends Notifier<ConversationState> {
  int _searchToken = 0;

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  @override
  ConversationState build() {
    // 订阅实时消息，更新列表排序、最后消息与未读数。
    final subscription = _repository.incomingMessages.listen(_onIncoming);
    ref.onDispose(subscription.cancel);
    return const ConversationState();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      // 非静默加载（首次进入 / 切换账号后）先清空列表，避免闪现上一个账号的数据。
      state = const ConversationState();
    }
    try {
      final conversations = await _repository.fetchConversations();
      state = state.copyWith(
        conversations: _sorted(conversations),
        loading: false,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: _friendlyError(error));
    }
  }

  Future<void> search(String keyword) async {
    final value = keyword.trim();
    if (value.isEmpty) {
      clearSearch();
      return;
    }
    final token = ++_searchToken;
    state = state.copyWith(keyword: keyword, searching: true, clearError: true);
    try {
      final results = await _repository.searchMessages(value);
      if (token != _searchToken) return; // 已有更新的搜索请求
      state = state.copyWith(searchResults: results, searching: false);
    } catch (error) {
      if (token != _searchToken) return;
      state = state.copyWith(
        searchResults: const [],
        searching: false,
        error: _friendlyError(error),
      );
    }
  }

  void clearSearch() {
    _searchToken++;
    state = state.copyWith(
      keyword: '',
      searchResults: const [],
      searching: false,
      clearError: true,
    );
  }

  /// 本地把某个会话设为已读（进入聊天页时调用）。
  Future<void> markRead(String conversationId) async {
    final updated = state.conversations.map((conversation) {
      if (conversation.id != conversationId) return conversation;
      return conversation.copyWith(unreadCount: 0);
    }).toList();
    state = state.copyWith(conversations: updated);
    try {
      await _repository.markRead(conversationId);
    } catch (_) {
      // 已读上报失败不阻塞 UI。
    }
  }

  /// 本地插入/更新会话（新建私聊后调用）。
  void upsert(Conversation conversation) {
    final list = [...state.conversations];
    final index = list.indexWhere((item) => item.id == conversation.id);
    if (index >= 0) {
      list[index] = conversation;
    } else {
      list.add(conversation);
    }
    state = state.copyWith(conversations: _sorted(list));
  }

  void _onIncoming(Message message) {
    final list = [...state.conversations];
    final index = list.indexWhere(
      (conversation) => conversation.id == message.conversationId,
    );
    if (index < 0) {
      // 未知会话（例如被拉入新群）→ 静默刷新列表。
      load(silent: true);
      return;
    }
    final conversation = list[index];
    list[index] = conversation.copyWith(
      lastMessage: message.content,
      lastMessageTime: message.timestamp,
      unreadCount: conversation.unreadCount + 1,
    );
    state = state.copyWith(conversations: _sorted(list));
  }

  List<Conversation> _sorted(List<Conversation> input) {
    final list = [...input];
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.lastMessageTime.compareTo(a.lastMessageTime);
    });
    return list;
  }

  String _friendlyError(Object error) {
    if (error is ApiException) return error.message;
    return '加载失败：$error';
  }
}

final conversationControllerProvider =
    NotifierProvider<ConversationController, ConversationState>(
      ConversationController.new,
    );
