import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../const/iwara.dart';
import 'cloudflare_provider.dart';
import 'refresh_token_interceptor.dart';

class NetworkProvider {
  static final NetworkProvider _singleton = NetworkProvider._internal();

  factory NetworkProvider() {
    return _singleton;
  }

  late Dio _dio;

  NetworkProvider._internal() {
    _dio = Dio();

    _dio.options.validateStatus = (status) => (status ?? 0) < 500;
    _dio.options.headers = {
      "origin": IwaraConst.origin,
      "referer": IwaraConst.referer,
      "accept": "application/json, text/plain, */*",
      "accept-language": "zh-CN,zh;q=0.9,en;q=0.8",
      "accept-encoding": "gzip",
      "user-agent":
          "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.6778.135 Mobile Safari/537.36"
    };
    _dio.options.sendTimeout = const Duration(seconds: 15);
    _dio.options.receiveTimeout = const Duration(seconds: 15);
    _dio.options.connectTimeout = const Duration(seconds: 15);
    _dio.interceptors.add(NormalizeInterceptor());
    _dio.interceptors.add(CloudflareInterceptor(_dio));
    _dio.interceptors.add(RefreshTokenInterceptor(_dio));
    _dio.interceptors.add(LogInterceptor());

    // if (StorageProvider.config[StorageKey.proxyEnable] ?? false) {
    //   String? proxyHost = StorageProvider.config[StorageKey.proxyHost];
    //   String? proxyPort = StorageProvider.config[StorageKey.proxyPort];

    //   if (proxyHost != null && proxyPort != null) {
    //     _dio.httpClientAdapter = IOHttpClientAdapter(createHttpClient: () {
    //       final client = HttpClient();
    //       client.findProxy = (uri) {
    //         return 'PROXY $proxyHost:$proxyPort';
    //       };
    //       client.badCertificateCallback =
    //           (X509Certificate cert, String host, int port) => true;
    //       return client;
    //     });
    //   }
    // }
  }

  void dispose() {
    _dio.close();
  }

  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) =>
      getFullUrl(
        "https://${IwaraConst.apiHost}$path",
        queryParameters: queryParameters,
        headers: headers,
      );

  Future<Response> getFullUrl(
    String url, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    final response = await _dio.get(
      url,
      queryParameters: queryParameters,
      options: Options(headers: headers),
    );

    return response;
  }

  Future<Response> postFullUrl(
    String url, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    dynamic data,
  }) async {
    final response = await _dio.post(
      url,
      queryParameters: queryParameters,
      options: Options(headers: headers),
      data: data,
    );

    return response;
  }

  Future<Response> post(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    dynamic data,
  }) =>
      postFullUrl(
        "https://${IwaraConst.apiHost}$path",
        queryParameters: queryParameters,
        headers: headers,
        data: data,
      );

  Future<Response> putFullUrl(
    String url, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    dynamic data,
  }) async {
    final response = await _dio.put(
      url,
      queryParameters: queryParameters,
      options: Options(headers: headers),
      data: data,
    );

    return response;
  }

  Future<Response> put(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    dynamic data,
  }) =>
      putFullUrl(
        "https://${IwaraConst.apiHost}$path",
        queryParameters: queryParameters,
        headers: headers,
        data: data,
      );

  Future<Response> deleteFullUrl(
    String url, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    dynamic data,
  }) async {
    final response = await _dio.delete(
      url,
      queryParameters: queryParameters,
      options: Options(headers: headers),
      data: data,
    );

    return response;
  }

  Future<Response> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    dynamic data,
  }) =>
      deleteFullUrl(
        "https://${IwaraConst.apiHost}$path",
        queryParameters: queryParameters,
        headers: headers,
        data: data,
      );
}

/// The Iwara API may return JSON as a (possibly double-encoded) string
/// instead of a decoded object. Decode string bodies here so every
/// endpoint parser sees the same Map/List shapes as before; plain-text
/// bodies (e.g. /rules, error messages) pass through unchanged.
class NormalizeInterceptor extends Interceptor {
  dynamic _normalize(dynamic data) {
    dynamic current = data;
    for (int i = 0; i < 3; i++) {
      if (current is String) {
        final text = current.trim();
        if (text.isEmpty) break;
        try {
          current = jsonDecode(text);
        } catch (_) {
          break;
        }
      } else {
        break;
      }
    }
    return current;
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    response.data = _normalize(response.data);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response != null) {
      err.response!.data = _normalize(err.response!.data);
    }
    handler.next(err);
  }
}

/// Attaches the stored cf_clearance cookie (with its bound
/// User-Agent) to API requests, and when Cloudflare still answers
/// with a managed-challenge HTML page, opens the WebView solver
/// once and retries the original request. If verification fails,
/// the HTML is replaced with a clear, user-readable message instead
/// of leaking raw challenge markup into the UI.
class CloudflareInterceptor extends Interceptor {
  final Dio _dio;
  CloudflareInterceptor(this._dio);

  void _attach(RequestOptions options) {
    final cookie = CloudflareProvider.cookie;
    final ua = CloudflareProvider.userAgent;
    if (cookie != null && cookie.isNotEmpty) {
      options.headers['cookie'] = cookie;
    }
    if (ua != null && ua.isNotEmpty) {
      options.headers['user-agent'] = ua;
    }
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _attach(options);
    handler.next(options);
  }

  @override
  Future<void> onResponse(
      Response response, ResponseInterceptorHandler handler) async {
    if (!CloudflareProvider.isChallenge(response)) {
      handler.next(response);
      return;
    }
    final options = response.requestOptions;
    if (options.extra['cfRetried'] == true) {
      response.data = {'message': CloudflareProvider.failureMessage};
      handler.next(response);
      return;
    }
    CloudflareProvider.clear();
    final solved = await CloudflareProvider.solve();
    if (!solved) {
      response.data = {'message': CloudflareProvider.failureMessage};
      handler.next(response);
      return;
    }
    try {
      options.extra['cfRetried'] = true;
      _attach(options);
      final retry = await _dio.fetch<dynamic>(options);
      handler.next(retry);
    } on DioException catch (e) {
      if (e.response != null && CloudflareProvider.isChallenge(e.response!)) {
        e.response!.data = {'message': CloudflareProvider.failureMessage};
        handler.next(e.response!);
      } else if (e.response != null) {
        handler.next(e.response!);
      } else {
        handler.next(response);
      }
    } catch (_) {
      response.data = {'message': CloudflareProvider.failureMessage};
      handler.next(response);
    }
  }

  @override
  Future<void> onError(
      DioException err, ErrorInterceptorHandler handler) async {
    // 503 (and any status >= 500) bypasses onResponse because of
    // validateStatus; without this the challenge never popped.
    final response = err.response;
    if (response == null || !CloudflareProvider.isChallenge(response)) {
      handler.next(err);
      return;
    }
    final options = err.requestOptions;
    if (options.extra['cfRetried'] == true) {
      response.data = {'message': CloudflareProvider.failureMessage};
      handler.resolve(response);
      return;
    }
    CloudflareProvider.clear();
    final solved = await CloudflareProvider.solve();
    if (!solved) {
      response.data = {'message': CloudflareProvider.failureMessage};
      handler.resolve(response);
      return;
    }
    try {
      options.extra['cfRetried'] = true;
      _attach(options);
      final retry = await _dio.fetch<dynamic>(options);
      handler.resolve(retry);
    } on DioException catch (e) {
      if (e.response != null) {
        if (CloudflareProvider.isChallenge(e.response!)) {
          e.response!.data = {'message': CloudflareProvider.failureMessage};
        }
        handler.resolve(e.response!);
      } else {
        handler.next(e);
      }
    } catch (_) {
      response.data = {'message': CloudflareProvider.failureMessage};
      handler.resolve(response);
    }
  }
}
