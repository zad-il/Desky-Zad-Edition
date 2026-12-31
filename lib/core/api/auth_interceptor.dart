import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/api_constants.dart';
import '../storage/secure_storage.dart';

class AuthInterceptor extends Interceptor {
  final FlutterSecureStorage _storage;
  final void Function(String? reason)? onSessionExpired;
  static const String keyJwtToken = 'jwt_token';

  AuthInterceptor(this._storage, {this.onSessionExpired});

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers['User-Agent'] = ApiConstants.userAgent;
    options.headers['Content-Type'] = 'application/json';

    String? token;
    try {
      token = await readAuthToken(_storage);
    } catch (_) {}

    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = '${ApiConstants.jwtPrefix}$token';
    } else {
      options.headers.remove('Authorization');
    }

    return handler.next(options);
  }

  void _checkAuthStatus(Response<dynamic>? response, RequestOptions options) {
    final status = response?.statusCode;
    final hasAuth = options.headers.containsKey('Authorization');
    if ((status == 401 || status == 403) && hasAuth) {
      onSessionExpired?.call('Session expired (HTTP $status).');
    }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _checkAuthStatus(response, response.requestOptions);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _checkAuthStatus(err.response, err.requestOptions);
    handler.next(err);
  }
}
