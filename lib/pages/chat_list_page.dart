import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/rive_assets.dart';
import '../models/conversation.dart';
import '../models/search_hit.dart';
import '../state/conversation_controller.dart';
import '../state/notification_controller.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/background_picker_dialog.dart';
import '../widgets/connection_banner.dart';
import '../widgets/conversation_tile.dart';
import '../widgets/empty_state.dart';
import '../widgets/notification_bar.dart';
import '../widgets/rive_animation_slot.dart';
import '../widgets/search_field.dart';
import '../widgets/search_result_panel.dart';
import 'chat_page.dart';
import 'new_chat_sheet.dart';
import 'profile_page.dart';

/// 会话列表页（好友私聊 + 群聊）：搜索、未读角标、空状态 Rive。
class ChatListPage extends ConsumerStatefulWidget {
  const ChatListPage({super.key});

  @override
  ConsumerState<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends ConsumerState<ChatListPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(conversationControllerProvider.notifier).load();
    });
  }

  Future<void> _openConversation(Conversation conversation) async {
    await ref
        .read(conversationControllerProvider.notifier)
        .markRead(conversation.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(conversation: conversation),
      ),
    );
    if (!mounted) return;
    // 返回后刷新最后消息与未读。
    ref.read(conversationControllerProvider.notifier).load(silent: true);
  }

  void _openSearchHit(SearchHit hit) {
    final conversations = ref.read(conversationControllerProvider).conversations;
    Conversation? target;
    for (final conversation in conversations) {
      if (conversation.id == hit.conversationId) {
        target = conversation;
        break;
      }
    }
    target ??= Conversation(
      id: hit.conversationId,
      type: hit.type,
      title: hit.conversationTitle,
      memberCount: hit.type == ConversationType.group ? 3 : 2,
    );
    _openConversation(target);
  }

  Future<void> _startNewChat() async {
    final conversation = await showNewChatSheet(context);
    if (conversation == null || !mounted) return;
    ref.read(conversationControllerProvider.notifier).upsert(conversation);
    await _openConversation(conversation);
  }

  /// 点击通知栏：清掉该会话的通知并进入聊天页。
  void _openNotification(MessageNotification notification) {
    ref
        .read(notificationControllerProvider.notifier)
        .dismissConversation(notification.conversationId);
    final conversations = ref.read(conversationControllerProvider).conversations;
    Conversation? target;
    for (final conversation in conversations) {
      if (conversation.id == notification.conversationId) {
        target = conversation;
        break;
      }
    }
    target ??= Conversation(
      id: notification.conversationId,
      type: notification.type,
      title: notification.title,
      memberCount: notification.type == ConversationType.group ? 3 : 2,
    );
    _openConversation(target);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(conversationControllerProvider);
    final status = ref.watch(connectionControllerProvider);
    final controller = ref.read(conversationControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConfig.appName),
        actions: [
          IconButton(
            tooltip: '聊天背景',
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => showBackgroundPicker(context),
          ),
          IconButton(
            tooltip: '个人页',
            icon: const Icon(Icons.person_outline),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfilePage()),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _startNewChat,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        tooltip: '发起聊天',
        child: const Icon(Icons.add_comment_outlined, size: 22),
      ),
      body: Column(
        children: [
          NotificationBar(onOpen: _openNotification),
          ConnectionBanner(status: status),
          SearchField(
            onChanged: (keyword) {
              if (keyword.isEmpty) {
                controller.clearSearch();
              } else {
                controller.search(keyword);
              }
            },
          ),
          Expanded(child: _buildContent(state, controller)),
        ],
      ),
    );
  }

  Widget _buildContent(
    ConversationState state,
    ConversationController controller,
  ) {
    if (state.loading && state.conversations.isEmpty) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
    }

    if (state.error != null && state.conversations.isEmpty && !state.isSearchMode) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              state.error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: controller.load, child: const Text('重新加载')),
          ],
        ),
      );
    }

    if (state.isSearchMode) {
      return SearchResultPanel(
        keyword: state.keyword,
        hits: state.searchResults,
        searching: state.searching,
        onTap: _openSearchHit,
      );
    }

    if (state.conversations.isEmpty) {
      return EmptyState(
        title: '还没有会话',
        subtitle: '点击右下角按钮，选择和好友聊天或进入群聊',
        illustration: RiveAnimationSlot(
          assetPath: RiveAssets.emptyState,
          placeholderLabel: 'empty_state.riv',
          stateMachineName: RiveAssets.emptyMachine,
          initialBooleans: const {RiveAssets.emptyIsEmpty: true},
          width: 200,
          height: 200,
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => controller.load(silent: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: state.conversations.length,
        separatorBuilder: (_, _) => const Divider(height: 0.6, indent: 72),
        itemBuilder: (context, index) {
          final conversation = state.conversations[index];
          return ConversationTile(
            conversation: conversation,
            onTap: () => _openConversation(conversation),
          );
        },
      ),
    );
  }
}
