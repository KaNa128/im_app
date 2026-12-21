import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/message_bubble.dart';

/// 新建群聊：填写群名称 + 勾选好友，创建成功后返回新会话。
class CreateGroupPage extends ConsumerStatefulWidget {
  const CreateGroupPage({super.key});

  @override
  ConsumerState<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends ConsumerState<CreateGroupPage> {
  final TextEditingController _nameController = TextEditingController();
  final Set<String> _selectedIds = <String>{};

  late final Future<List<User>> _contactsFuture;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _contactsFuture = ref.read(chatRepositoryProvider).fetchContacts();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final title = _nameController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请输入群聊名称')));
      return;
    }
    if (_selectedIds.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请至少选择一位好友')));
      return;
    }

    setState(() => _submitting = true);
    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .createGroup(title: title, memberIds: _selectedIds.toList());
      if (!mounted) return;
      Navigator.of(context).pop(conversation);
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('创建群聊失败：$error')));
    }
  }

  void _toggle(String userId) {
    setState(() {
      if (!_selectedIds.remove(userId)) {
        _selectedIds.add(userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('新建群聊'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('创建'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _nameController,
                  maxLength: 20,
                  style: const TextStyle(fontSize: 15),
                  decoration: const InputDecoration(
                    labelText: '群聊名称',
                    hintText: '例如：Flutter 期末答辩组',
                    counterText: '',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '已选择 ${_selectedIds.length} 位好友（群聊含自己共 ${_selectedIds.length + 1} 人）',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            alignment: Alignment.centerLeft,
            child: const Text(
              '选择群成员',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Container(
              color: Colors.white,
              child: FutureBuilder<List<User>>(
                future: _contactsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    );
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        '好友加载失败：${snapshot.error}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    );
                  }
                  final contacts = snapshot.data ?? const <User>[];
                  if (contacts.isEmpty) {
                    return const Center(
                      child: Text(
                        '暂无好友可邀请',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: contacts.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 0.6, indent: 68),
                    itemBuilder: (context, index) {
                      final user = contacts[index];
                      final selected = _selectedIds.contains(user.id);
                      return ListTile(
                        leading: AvatarBadge(name: user.name, size: 40),
                        title: Text(
                          user.name,
                          style: const TextStyle(fontSize: 15),
                        ),
                        subtitle: Text(
                          user.online ? '在线' : '离线',
                          style: TextStyle(
                            fontSize: 11,
                            color: user.online
                                ? AppColors.primary
                                : AppColors.textTertiary,
                          ),
                        ),
                        trailing: Checkbox(
                          value: selected,
                          activeColor: AppColors.primary,
                          onChanged: (_) => _toggle(user.id),
                        ),
                        onTap: () => _toggle(user.id),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
