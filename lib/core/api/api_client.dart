import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/api_constants.dart';
import '../storage/secure_storage.dart';
import 'auth_interceptor.dart';

class ApiClient {
  /// Shared default client reusing a single [Dio] connection pool and
  /// interceptor chain across repositories.
  static final ApiClient shared = ApiClient();

  final Dio dio;
  void Function({int? serverTimeMs})? _onOnline;
  void Function(String? reason)? _onOffline;
  void Function(String? reason)? _onSessionExpired;

  void bindConnectionHooks({
    void Function({int? serverTimeMs})? onOnline,
    void Function(String? reason)? onOffline,
    void Function(String? reason)? onSessionExpired,
  }) {
    _onOnline = onOnline;
    _onOffline = onOffline;
    _onSessionExpired = onSessionExpired;
  }

  void clearConnectionHooks() {
    _onOnline = null;
    _onOffline = null;
    _onSessionExpired = null;
  }

  ApiClient({
    Dio? customDio,
    FlutterSecureStorage? storage,
    void Function({int? serverTimeMs})? onOnline,
    void Function(String? reason)? onOffline,
    void Function(String? reason)? onSessionExpired,
  })  : _onOnline = onOnline,
        _onOffline = onOffline,
        _onSessionExpired = onSessionExpired,
        dio = customDio ??
            Dio(
              BaseOptions(
                baseUrl: ApiConstants.baseUrl,
                connectTimeout: const Duration(seconds: 15),
                sendTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 15),
                validateStatus: (status) => status != null && status < 500,
              ),
            ) {
    if (customDio == null) {
      dio.interceptors.add(
        AuthInterceptor(
          storage ?? appSecureStorage,
          onSessionExpired: (reason) => _onSessionExpired?.call(reason),
        ),
      );
      dio.interceptors.add(
        InterceptorsWrapper(
          onResponse: (response, handler) {
            final status = response.statusCode ?? 0;
            if (status >= 500) {
              _onOffline?.call('HTTP $status');
            } else if (status >= 200 && status < 300 && response.data is Map) {
              _onOnline?.call();
            }
            handler.next(response);
          },
          onError: (err, handler) {
            final status = err.response?.statusCode;
            final isConnectivityError =
                err.type == DioExceptionType.connectionTimeout ||
                    err.type == DioExceptionType.sendTimeout ||
                    err.type == DioExceptionType.receiveTimeout ||
                    err.type == DioExceptionType.connectionError ||
                    err.error is SocketException ||
                    (status != null && status >= 500);
            if (isConnectivityError) {
              _onOffline?.call(err.message ?? err.type.name);
            }
            handler.next(err);
          },
        ),
      );
      if (kDebugMode) {
        dio.interceptors.add(
          LogInterceptor(
            requestHeader: false,
            requestBody: true,
            responseHeader: false,
            responseBody: true,
            error: true,
            logPrint: (obj) => debugPrint('[API] $obj'),
          ),
        );
      }
    }
  }

  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    String? baseUrl,
  }) {
    final target = baseUrl != null ? '$baseUrl$path' : path;
    return dio.get(target, queryParameters: queryParameters, options: options);
  }

  Future<Response> post(
    String path, {
    dynamic data,
    Options? options,
    String? baseUrl,
  }) {
    final target = baseUrl != null ? '$baseUrl$path' : path;
    return dio.post(target, data: data, options: options);
  }

  Future<Response> put(
    String path, {
    dynamic data,
    Options? options,
    String? baseUrl,
  }) {
    final target = baseUrl != null ? '$baseUrl$path' : path;
    return dio.put(target, data: data, options: options);
  }

  Future<Response> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    dynamic data,
    Options? options,
    String? baseUrl,
  }) {
    final target = baseUrl != null ? '$baseUrl$path' : path;
    return dio.delete(
      target,
      queryParameters: queryParameters,
      data: data,
      options: options,
    );
  }
}
