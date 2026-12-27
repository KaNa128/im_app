import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../models/user.dart';
import '../state/conversation_controller.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/message_bubble.dart';

/// 好友与群聊管理：可删除好友（同时清空聊天记录）或删除群聊。
class ManageChatsPage extends ConsumerStatefulWidget {
  const ManageChatsPage({super.key});

  @override
  ConsumerState<ManageChatsPage> createState() => _ManageChatsPageState();
}

class _ManageChatsPageState extends ConsumerState<ManageChatsPage> {
  List<User> _contacts = const [];
  List<Conversation> _groups = const [];
  Set<String> _favoriteIds = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repository = ref.read(chatRepositoryProvider);
      final results = await Future.wait([
        repository.fetchContacts(),
        repository.fetchGroups(),
        repository.fetchFavoriteFriendIds(),
      ]);
      if (!mounted) return;
      setState(() {
        _contacts = results[0] as List<User>;
        _groups = results[1] as List<Conversation>;
        _favoriteIds = results[2] as Set<String>;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '加载失败：$error';
      });
    }
  }

  /// 收藏的好友排在前面。
  List<User> get _sortedContacts {
    final list = [..._contacts];
    list.sort((a, b) {
      final fa = _favoriteIds.contains(a.id) ? 0 : 1;
      final fb = _favoriteIds.contains(b.id) ? 0 : 1;
      return fa.compareTo(fb);
    });
    return list;
  }

  Future<void> _toggleFavorite(User friend) async {
    try {
      final favorite = await ref
          .read(chatRepositoryProvider)
          .toggleFavoriteFriend(friend.id);
      if (!mounted) return;
      setState(() {
        if (favorite) {
          _favoriteIds = {..._favoriteIds, friend.id};
        } else {
          _favoriteIds = {..._favoriteIds}..remove(friend.id);
        }
      });
      _toast(favorite ? '已收藏「${friend.name}」' : '已取消收藏「${friend.name}」');
    } catch (error) {
      _toast('收藏失败：$error');
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String content,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteFriend(User friend) async {
    final confirmed = await _confirm(
      title: '删除好友',
      content: '确定删除好友「${friend.name}」吗？\n与 TA 的聊天记录会一起删除。',
    );
    if (confirmed != true) return;
    try {
      await ref.read(chatRepositoryProvider).deleteFriend(friend.id);
      await ref
          .read(conversationControllerProvider.notifier)
          .load(silent: true);
      if (!mounted) return;
      setState(() {
        _contacts = _contacts.where((item) => item.id != friend.id).toList();
        _favoriteIds = {..._favoriteIds}..remove(friend.id);
      });
      _toast('已删除好友「${friend.name}」');
    } catch (error) {
      _toast('删除好友失败：$error');
    }
  }

  Future<void> _deleteGroup(Conversation group) async {
    final confirmed = await _confirm(
      title: '删除群聊',
      content: '确定删除群聊「${group.title}」吗？\n群聊会从你的会话列表中移除。',
    );
    if (confirmed != true) return;
    try {
      await ref.read(chatRepositoryProvider).deleteGroup(group.id);
      await ref
          .read(conversationControllerProvider.notifier)
          .load(silent: true);
      if (!mounted) return;
      setState(() {
        _groups = _groups.where((item) => item.id != group.id).toList();
      });
      _toast('已删除群聊「${group.title}」');
    } catch (error) {
      _toast('删除群聊失败：$error');
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('好友与群聊')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                setState(() => _loading = true);
                _load();
              },
              child: const Text('重新加载'),
            ),
          ],
        ),
      );
    }

    final contacts = _sortedContacts;

    return ListView(
      children: [
        _sectionHeader(
          _favoriteIds.isEmpty
              ? '好友（${_contacts.length}）'
              : '好友（${_contacts.length}）· 收藏 ${_favoriteIds.length}',
        ),
        if (contacts.isEmpty)
          _emptyHint('暂无好友')
        else
          _group([
            for (var i = 0; i < contacts.length; i++) ...[
              _contactTile(contacts[i]),
              if (i != contacts.length - 1)
                const Divider(height: 0.6, indent: 62),
            ],
          ]),
        const SizedBox(height: 10),
        _sectionHeader('群聊（${_groups.length}）'),
        if (_groups.isEmpty)
          _emptyHint('暂无群聊')
        else
          _group([
            for (var i = 0; i < _groups.length; i++) ...[
              _groupTile(_groups[i]),
              if (i != _groups.length - 1)
                const Divider(height: 0.6, indent: 62),
            ],
          ]),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _emptyHint(String text) {
    return Container(
      color: Colors.white.withValues(alpha: 0.86),
      padding: const EdgeInsets.symmetric(vertical: 18),
      alignment: Alignment.center,
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
      ),
    );
  }

  Widget _contactTile(User friend) {
    return ListTile(
      leading: AvatarBadge(name: friend.name, size: 40),
      title: Text(friend.name, style: const TextStyle(fontSize: 15)),
      subtitle: Text(
        friend.signature ?? (friend.online ? '在线' : '离线'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: _favoriteIds.contains(friend.id) ? '取消收藏' : '收藏好友',
            icon: Icon(
              _favoriteIds.contains(friend.id) ? Icons.star : Icons.star_border,
              size: 20,
              color: _favoriteIds.contains(friend.id)
                  ? const Color(0xFFF5A623)
                  : AppColors.textTertiary,
            ),
            onPressed: () => _toggleFavorite(friend),
          ),
          IconButton(
            tooltip: '删除好友',
            icon: const Icon(
              Icons.person_remove_outlined,
              size: 20,
              color: AppColors.danger,
            ),
            onPressed: () => _deleteFriend(friend),
          ),
        ],
      ),
    );
  }

  Widget _groupTile(Conversation group) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFE8E8E8),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Icon(Icons.groups, color: Color(0xFF6B6B6B)),
      ),
      title: Text(group.title, style: const TextStyle(fontSize: 15)),
      subtitle: Text(
        '群聊 · ${group.memberCount} 人',
        style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
      ),
      trailing: IconButton(
        tooltip: '删除群聊',
        icon: const Icon(
          Icons.delete_outline,
          size: 20,
          color: AppColors.danger,
        ),
        onPressed: () => _deleteGroup(group),
      ),
    );
  }

  Widget _group(List<Widget> children) {
    return Material(
      color: Colors.white.withValues(alpha: 0.86),
      child: Column(children: children),
    );
  }
}
