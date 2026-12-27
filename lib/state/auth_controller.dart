import 'dart:async';

import '../models/user.dart';
import '../services/chat_repository.dart';
import '../services/http_client.dart';
import 'providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AuthStatus { loggedOut, loggingIn, loggedIn }

/// 登录态。
class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.token,
    this.error,
  });

  const AuthState.loggedOut() : this(status: AuthStatus.loggedOut);

  final AuthStatus status;
  final User? user;
  final String? token;
  final String? error;

  bool get isLoggedIn => status == AuthStatus.loggedIn;
  bool get isLoggingIn => status == AuthStatus.loggingIn;

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    String? token,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      token: token ?? this.token,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState.loggedOut();

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  /// 登录并建立 WebSocket 连接。返回是否成功。
  Future<bool> login(String username, String password) async {
    state = state.copyWith(
      status: AuthStatus.loggingIn,
      clearError: true,
    );
    try {
      final result = await _repository.login(username.trim(), password);
      await _repository.connect();
      state = AuthState(
        status: AuthStatus.loggedIn,
        user: result.user,
        token: result.token,
      );
      return true;
    } catch (error) {
      state = AuthState.loggedOut().copyWith(error: _friendlyError(error));
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await _repository.logout();
    } finally {
      state = const AuthState.loggedOut();
    }
  }

  /// 修改本人昵称，成功后同步到登录态。返回是否成功。
  Future<bool> updateName(String name) async {
    final value = name.trim();
    if (value.isEmpty) return false;
    try {
      final user = await _repository.updateProfileName(value);
      state = state.copyWith(user: user);
      return true;
    } catch (_) {
      return false;
    }
  }

  void clearError() {
    if (state.error == null) return;
    state = state.copyWith(clearError: true);
  }

  String _friendlyError(Object error) {
    if (error is ApiException) return error.message;
    if (error is TimeoutException) return '连接超时，请检查网络后重试';
    return '登录失败：$error';
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
