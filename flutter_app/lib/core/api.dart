import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Json = Map<String, dynamic>;
const apiBase = String.fromEnvironment(
  'API_URL',
  defaultValue: kIsWeb ? '' : 'http://127.0.0.1:4180',
);

class ApiProblem implements Exception {
  const ApiProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

class Api {
  final _client = Dio(
    BaseOptions(
      baseUrl: apiBase,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 20),
      headers: {if (kIsWeb) 'X-MedCare-Client': 'web'},
      extra: {if (kIsWeb) 'withCredentials': true},
    ),
  );
  String? _token;
  VoidCallback? onExpiry;

  Future<Json> request(String path, {String method = 'GET', Json? body}) async {
    try {
      final response = await _client.request<dynamic>(
        '/api$path',
        data: body,
        options: Options(
          method: method,
          headers: {if (_token != null) 'Authorization': 'Bearer $_token'},
        ),
      );
      if (response.statusCode == 204) return {};
      final json = response.data as Json;
      if (!kIsWeb && json['token'] is String) _token = json['token'];
      return json;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      if (status == 401 && path != '/auth/login') {
        _token = null;
        onExpiry?.call();
        throw const ApiProblem('Your session ended. Please log in again.');
      }
      if (data is Json) {
        if (data['fields'] is List && (data['fields'] as List).isNotEmpty) {
          throw ApiProblem(data['fields'].first['message']);
        }
        if (data['error'] is String) throw ApiProblem(data['error']);
      }
      throw const ApiProblem(
        'Could not reach MedCare. Check your connection and try again.',
      );
    }
  }

  Future<Json> post(String path, [Json? data]) =>
      request(path, method: 'POST', body: data);
  void close() => _client.close();
}

final apiProvider = Provider<Api>((ref) {
  final client = Api();
  ref.onDispose(client.close);
  return client;
});

class Session extends Notifier<Json?> {
  @override
  Json? build() {
    final api = ref.watch(apiProvider);
    api.onExpiry = () => state = null;
    if (kIsWeb) _restore(api);
    return null;
  }

  Future<void> _restore(Api api) async {
    try {
      final response = await api.request('/auth/session');
      if (ref.mounted && state == null) state = response['user'];
    } on ApiProblem {
      // Browsing remains available if the session check is temporarily unavailable.
    }
  }

  Future<void> authenticate(Json values, {required bool register}) async {
    final data = await ref
        .read(apiProvider)
        .post(register ? '/auth/register' : '/auth/login', values);
    state = data['user'];
  }

  Future<void> logout() async {
    final api = ref.read(apiProvider);
    await api.post('/auth/logout');
    api._token = null;
    state = null;
  }
}

final sessionProvider = NotifierProvider<Session, Json?>(Session.new);
