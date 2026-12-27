import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:im_app/models/conversation.dart';
import 'package:im_app/pages/chat_list_page.dart';
import 'package:im_app/pages/manage_chats_page.dart';
import 'package:im_app/pages/profile_page.dart';
import 'package:im_app/state/appearance_controller.dart';
import 'package:im_app/state/notification_controller.dart';
import 'package:im_app/state/providers.dart';
import 'package:im_app/theme/app_theme.dart';
import 'package:im_app/widgets/notification_bar.dart';

class _FakeNotifications extends NotificationController {
  @override
  List<MessageNotification> build() => const [
    MessageNotification(
      conversationId: 'pv_u_zhangwei',
      title: '张伟',
      senderName: '张伟',
      content: '周五前把演示视频发我一下。',
      timestamp: 0,
      type: ConversationType.private,
    ),
  ];
}

void main() {
  test('对方回复的消息会被通知栏收集', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final repository = container.read(chatRepositoryProvider);
    await repository.login('demo', '123456');
    await repository.connect();
    // Mock 连接握手 250ms 后才进入 connected。
    await Future<void>.delayed(const Duration(milliseconds: 400));

    final subscription = container.listen(
      notificationControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    final conversations = await repository.fetchConversations();
    final target = conversations.firstWhere(
      (conversation) => conversation.type == ConversationType.private,
    );

    repository
        .sendMessage(
          conversationId: target.id,
          content: '在吗',
          clientMsgId: 'c-test-1',
        )
        .ignore();
    // Mock 服务端 1.6s 后回一条消息。
    await Future<void>.delayed(const Duration(milliseconds: 2300));

    final items = container.read(notificationControllerProvider);
    expect(items, hasLength(1));
    expect(items.first.conversationId, target.id);
    expect(items.first.content.isNotEmpty, isTrue);
    expect(items.first.title, target.title);
  });

  testWidgets('会话列表：未读角标渲染在头像左上角', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightFor(AppBackgroundPreset.heart),
          home: const ChatListPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('张伟'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    final badge = find.text('3');
    final avatarTitle = find.text('F');
    expect(
      tester.getCenter(badge).dx,
      lessThan(tester.getCenter(avatarTitle).dx),
      reason: '未读红圈应在头像左上角',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('通知栏：展示最新一条新消息', (tester) async {
    final container = ProviderContainer(
      overrides: [
        notificationControllerProvider.overrideWith(_FakeNotifications.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightFor(AppBackgroundPreset.heart),
          home: Scaffold(body: NotificationBar(onOpen: (_) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('新消息通知'), findsOneWidget);
    expect(find.textContaining('周五前把演示视频发我一下。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('个人页：居中弹窗选择背景壁纸', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightFor(AppBackgroundPreset.heart),
          home: const ProfilePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('聊天背景'));
    await tester.pumpAndSettle();

    expect(find.text('粉色心动'), findsOneWidget);
    expect(find.text('薄荷气泡'), findsOneWidget);
    expect(find.text('暖阳云朵'), findsOneWidget);

    await tester.tap(find.text('薄荷气泡'));
    await tester.pumpAndSettle();
    expect(
      container.read(appearanceControllerProvider),
      AppBackgroundPreset.mint,
    );
    expect(tester.takeException(), isNull);
  });

  test('不同账号的数据互相隔离：删除好友、改名字互不影响', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final repository = container.read(chatRepositoryProvider);

    // demo：删除好友张伟
    await repository.login('demo', '123456');
    await repository.deleteFriend('u_zhangwei');
    final demoConversations = await repository.fetchConversations();
    expect(demoConversations.any((c) => c.title == '张伟'), isFalse);

    // 换 alice：张伟还在，且可以单独改昵称
    await repository.logout();
    final alice = await repository.login('alice', '123456');
    expect(alice.user.name, 'alice');
    final aliceConversations = await repository.fetchConversations();
    expect(aliceConversations.any((c) => c.title == '张伟'), isTrue);

    final renamed = await repository.updateProfileName('Alice');
    expect(renamed.name, 'Alice');

    // 回到 demo：删除结果仍保留
    await repository.logout();
    await repository.login('demo', '123456');
    final demoAgain = await repository.fetchConversations();
    expect(demoAgain.any((c) => c.title == '张伟'), isFalse);
  });

  testWidgets('好友与群聊页：确认后删除好友', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightFor(AppBackgroundPreset.heart),
          home: const ManageChatsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('张伟'), findsOneWidget);

    await tester.tap(find.byTooltip('删除好友').first);
    await tester.pumpAndSettle();
    expect(find.text('删除好友'), findsOneWidget);

    await tester.tap(find.text('删除'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('张伟'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('个人页：居中弹窗修改名字', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightFor(AppBackgroundPreset.heart),
          home: const ProfilePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('修改名字'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '小明');
    await tester.tap(find.text('保存'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('小明'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('搜索支持中文内容和名字', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final repository = container.read(chatRepositoryProvider);
    await repository.login('demo', '123456');

    // 中文单字
    final single = await repository.searchMessages('好');
    expect(single, isNotEmpty);

    // 中文词语
    final chinese = await repository.searchMessages('期末');
    expect(chinese, isNotEmpty);

    // 名字：好友名、群名
    final byFriend = await repository.searchMessages('李小雨');
    expect(byFriend.any((hit) => hit.conversationTitle == '李小雨'), isTrue);
    final byGroup = await repository.searchMessages('家人');
    expect(byGroup.any((hit) => hit.conversationTitle == '家人群'), isTrue);
  });

  test('好友收藏：可切换且按账号隔离', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final repository = container.read(chatRepositoryProvider);
    await repository.login('demo', '123456');

    expect(await repository.fetchFavoriteFriendIds(), isEmpty);
    expect(await repository.toggleFavoriteFriend('u_lixiaoyu'), isTrue);
    expect(
      await repository.fetchFavoriteFriendIds(),
      contains('u_lixiaoyu'),
    );

    // 另一个账号看不到 demo 的收藏。
    await repository.logout();
    await repository.login('alice', '123456');
    expect(await repository.fetchFavoriteFriendIds(), isEmpty);

    // 回到 demo 仍在。
    await repository.logout();
    await repository.login('demo', '123456');
    expect(
      await repository.fetchFavoriteFriendIds(),
      contains('u_lixiaoyu'),
    );
  });
}
