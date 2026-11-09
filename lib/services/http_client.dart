import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// 统一的接口异常（code 与《接口契约表》一致）。
class ApiException implements Exception {
  const ApiException(this.code, this.message);

  final int code;
  final String message;

  @override
  String toString() => 'ApiException($code): $message';
}

/// 极简 HTTP 封装：拼接 baseUrl、附带 Bearer token、超时、统一解包。
///
/// 服务端响应约定：`{"code": 0, "message": "ok", "data": {...}}`
class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String? token;

  Uri _buildUri(String path, Map<String, String>? query) {
    final base = Uri.parse(AppConfig.apiBaseUrl);
    return base.replace(
      path: path,
      queryParameters: query == null || query.isEmpty ? null : query,
    );
  }

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
  };

  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    final response = await _client
        .get(_buildUri(path, query), headers: _headers)
        .timeout(AppConfig.httpTimeout);
    return _unwrap(response);
  }

  Future<dynamic> post(String path, {Object? body}) async {
    final response = await _client
        .post(
          _buildUri(path, null),
          headers: _headers,
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(AppConfig.httpTimeout);
    return _unwrap(response);
  }

  dynamic _unwrap(http.Response response) {
    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {
      json = null;
    }

    if (json == null) {
      throw ApiException(response.statusCode, '服务端返回格式异常');
    }

    final code = (json['code'] as num?)?.toInt() ?? response.statusCode;
    if (code != 0) {
      throw ApiException(code, json['message']?.toString() ?? '请求失败');
    }
    return json['data'];
  }

  void dispose() => _client.close();
}
