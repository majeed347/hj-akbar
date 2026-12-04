import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import '../storage/secure_local_db.dart';

class ApiClient {
  final SecureLocalDb _localDb;
  late final Dio _dio;
  bool _isRefreshing = false;

  ApiClient(this._localDb) {
    final baseUrl = AppConfig.apiBaseUrl;
    if (kReleaseMode && AppConfig.requireHttpsInRelease && !baseUrl.startsWith('https://')) {
      throw StateError('Production builds must use HTTPS API_BASE_URL.');
    }

    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _localDb.getAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onError: (err, handler) async {
        if (err.response?.statusCode == 401 && !_isRefreshing && !err.requestOptions.path.contains('/auth/login/')) {
          _isRefreshing = true;
          try {
            final refresh = await _localDb.getRefreshToken();
            if (refresh != null && refresh.isNotEmpty) {
              final resp = await Dio(BaseOptions(baseUrl: baseUrl)).post('/auth/refresh/', data: {'refresh': refresh});
              final newAccess = resp.data['access'] as String;
              final newRefresh = (resp.data['refresh'] as String?) ?? refresh;
              await _localDb.saveTokens(newAccess, newRefresh);
              err.requestOptions.headers['Authorization'] = 'Bearer $newAccess';
              final retryResp = await _dio.fetch(err.requestOptions);
              _isRefreshing = false;
              return handler.resolve(retryResp);
            }
          } catch (_) {
            // Token expired or revoked
          }
          _isRefreshing = false;
        }
        return handler.next(err);
      },
    ));
  }

  Future<Map<String, dynamic>> login(String phone, String password) async {
    final resp = await _dio.post('/auth/login/', data: {'phone': phone, 'password': password});
    return Map<String, dynamic>.from(resp.data as Map);
  }

  Future<void> logout(String? refreshToken) async {
    try {
      await _dio.post('/auth/logout/', data: {'refresh': refreshToken ?? ''});
    } catch (_) {}
  }

  Future<Map<String, dynamic>> fetchMe() async {
    final resp = await _dio.get('/auth/me/');
    return Map<String, dynamic>.from(resp.data as Map);
  }

  Future<Map<String, dynamic>> syncPush(List<Map<String, dynamic>> operations) async {
    final resp = await _dio.post('/sync/push/', data: {'operations': operations});
    return Map<String, dynamic>.from(resp.data as Map);
  }

  Future<Map<String, dynamic>> syncPull() async {
    final resp = await _dio.get('/sync/pull/');
    return Map<String, dynamic>.from(resp.data as Map);
  }

  Future<List<dynamic>> listUsers() async {
    final resp = await _dio.get('/users/');
    return List<dynamic>.from(resp.data as List);
  }

  Future<Map<String, dynamic>> createUser(Map<String, dynamic> data) async {
    final resp = await _dio.post('/users/', data: data);
    return Map<String, dynamic>.from(resp.data as Map);
  }

  Future<Map<String, dynamic>> updateUser(String id, Map<String, dynamic> data) async {
    final resp = await _dio.patch('/users/$id/', data: data);
    return Map<String, dynamic>.from(resp.data as Map);
  }

  Future<Map<String, dynamic>> toggleUserActive(String id) async {
    final resp = await _dio.post('/users/$id/toggle-active/');
    return Map<String, dynamic>.from(resp.data as Map);
  }

  Future<void> deleteUser(String id) async {
    await _dio.delete('/users/$id/');
  }

  Future<Map<String, dynamic>> advanceEmployeeCycle({String action = 'advance', String? employeeId}) async {
    final resp = await _dio.post('/employees/process-cycles/', data: {'action': action, 'employeeId': employeeId});
    return Map<String, dynamic>.from(resp.data as Map);
  }
}
