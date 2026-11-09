import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/ws_event.dart';
import '../services/chat_api.dart';
import '../services/chat_repository.dart';
import '../services/mock/mock_chat_api.dart';
import '../services/mock/mock_server.dart';
import '../services/mock/mock_ws_client.dart';
import '../services/ws_client.dart';

/// 演示数据服务端（Mock 模式下的内存"数据库"）。
final mockServerProvider = Provider<MockServer>((ref) => MockServer());

/// HTTP 数据接口：Mock 或真实后端，二选一。
final chatApiProvider = Provider<ChatApi>((ref) {
  if (AppConfig.useMock) {
    return MockChatApi(ref.watch(mockServerProvider));
  }
  return HttpChatApi();
});

/// WebSocket 客户端：Mock 或真实实现。
final wsClientProvider = Provider<WsClient>((ref) {
  final client = AppConfig.useMock
      ? MockWsClient(ref.watch(mockServerProvider)) as WsClient
      : RealWsClient();
  ref.onDispose(client.dispose);
  return client;
});

/// 数据聚合层。
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final repository = ChatRepository(
    api: ref.watch(chatApiProvider),
    ws: ref.watch(wsClientProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

/// 连接状态（供顶部横幅 / 发送按钮禁用）。
class ConnectionController extends Notifier<ConnectionStatus> {
  @override
  ConnectionStatus build() {
    final repository = ref.read(chatRepositoryProvider);
    final subscription = repository.connectionStatus.listen((status) {
      state = status;
    });
    ref.onDispose(subscription.cancel);
    // 以当前实际状态作为初始值，避免错过早于订阅的连接事件。
    return repository.status;
  }
}

final connectionControllerProvider =
    NotifierProvider<ConnectionController, ConnectionStatus>(
      ConnectionController.new,
    );
