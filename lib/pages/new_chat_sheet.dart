import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../models/user.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/message_bubble.dart';
import 'create_group_page.dart';

/// 底部弹层：选择好友或群聊，返回一个 [Conversation] 供页面进入聊天。
Future<Conversation?> showNewChatSheet(BuildContext context) {
  return showModalBottomSheet<Conversation>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _NewChatSheet(),
  );
}

class _NewChatSheet extends ConsumerStatefulWidget {
  const _NewChatSheet();

  @override
  ConsumerState<_NewChatSheet> createState() => _NewChatSheetState();
}

class _NewChatSheetState extends ConsumerState<_NewChatSheet> {
  late Future<(List<User>, List<Conversation>)> _future;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<(List<User>, List<Conversation>)> _load() async {
    final repository = ref.read(chatRepositoryProvider);
    final results = await Future.wait([
      repository.fetchContacts(),
      repository.fetchGroups(),
    ]);
    return (results[0] as List<User>, results[1] as List<Conversation>);
  }

  Future<void> _openPrivateChat(User user) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .ensurePrivateConversation(user.id);
      if (!mounted) return;
      Navigator.of(context).pop(conversation);
    } catch (error) {
      if (!mounted) return;
      setState(() => _opening = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('打开会话失败：$error')));
    }
  }

  Future<void> _openCreateGroup() async {
    final conversation = await Navigator.of(context).push<Conversation>(
      MaterialPageRoute<Conversation>(
        builder: (_) => const CreateGroupPage(),
      ),
    );
    if (conversation == null || !mounted) return;
    Navigator.of(context).pop(conversation);
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.66;
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: height,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 34,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E2E2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
                child: Row(
                  children: [
                    const Text(
                      '发起聊天',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _openCreateGroup,
                      icon: const Icon(Icons.group_add_outlined, size: 16),
                      label: const Text(
                        '新建群聊',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                labelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  Tab(text: '好友'),
                  Tab(text: '群聊'),
                ],
              ),
              Expanded(
                child: FutureBuilder<(List<User>, List<Conversation>)>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      );
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          '加载失败：${snapshot.error}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    }
                    final contacts = snapshot.data?.$1 ?? const <User>[];
                    final groups = snapshot.data?.$2 ?? const <Conversation>[];
                    return TabBarView(
                      children: [
                        _buildContacts(contacts),
                        _buildGroups(groups),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContacts(List<User> contacts) {
    if (contacts.isEmpty) {
      return const Center(
        child: Text(
          '暂无好友',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      );
    }
    return ListView.separated(
      itemCount: contacts.length,
      separatorBuilder: (_, _) => const Divider(height: 0.6, indent: 68),
      itemBuilder: (context, index) {
        final user = contacts[index];
        return ListTile(
          leading: AvatarBadge(name: user.name, size: 40),
          title: Text(user.name, style: const TextStyle(fontSize: 15)),
          subtitle: Text(
            user.online ? '在线' : '离线',
            style: TextStyle(
              fontSize: 11,
              color: user.online ? AppColors.primary : AppColors.textTertiary,
            ),
          ),
          onTap: () => _openPrivateChat(user),
        );
      },
    );
  }

  Widget _buildGroups(List<Conversation> groups) {
    if (groups.isEmpty) {
      return const Center(
        child: Text(
          '暂无群聊',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      );
    }
    return ListView.separated(
      itemCount: groups.length,
      separatorBuilder: (_, _) => const Divider(height: 0.6, indent: 68),
      itemBuilder: (context, index) {
        final group = groups[index];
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
          onTap: () => Navigator.of(context).pop(group),
        );
      },
    );
  }
}
