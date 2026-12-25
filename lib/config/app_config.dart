import 'package:flutter/foundation.dart';

/// 全局配置：HTTP / WebSocket 地址、超时、分页大小等。
///
/// 地址可通过 `--dart-define` 覆盖：
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080 \
///                --dart-define=WS_URL=ws://192.168.1.10:8080/ws
class AppConfig {
  AppConfig._();

  /// 是否使用内置 Mock 后端（默认 true：无服务端也能完整演示）。
  ///
  /// 接入真实后端时：`--dart-define=USE_MOCK=false`
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: true,
  );

  static const String _apiBaseUrlOverride = String.fromEnvironment(
    'API_BASE_URL',
  );

  static const String _wsUrlOverride = String.fromEnvironment('WS_URL');

  /// 默认 HTTP 地址：Android 模拟器用 10.0.2.2 访问宿主机，其余用 localhost。
  static String get apiBaseUrl {
    if (_apiBaseUrlOverride.isNotEmpty) return _apiBaseUrlOverride;
    if (kIsWeb) return 'http://localhost:8080';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  /// 默认 WebSocket 地址。
  static String get wsUrl {
    if (_wsUrlOverride.isNotEmpty) return _wsUrlOverride;
    if (kIsWeb) return 'ws://localhost:8080/ws';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'ws://10.0.2.2:8080/ws';
    }
    return 'ws://localhost:8080/ws';
  }

  /// HTTP 请求超时。
  static const Duration httpTimeout = Duration(seconds: 12);

  /// 历史消息分页大小。
  static const int pageSize = 20;

  /// 发送消息等待服务端 ack 的超时。
  static const Duration sendTimeout = Duration(seconds: 10);

  /// 搜索输入防抖。
  static const Duration searchDebounce = Duration(milliseconds: 300);

  /// WS 心跳间隔。
  static const Duration heartbeatInterval = Duration(seconds: 25);

  /// 应用名称。
  static const String appName = '雪下得那么认真';
}
