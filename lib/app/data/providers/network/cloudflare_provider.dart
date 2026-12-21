import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';

/// Cloudflare managed-challenge handling for api.iwara.tv.
///
/// Iwara now puts api.iwara.tv behind a Cloudflare managed challenge:
/// plain HTTP clients get an HTML "Just a moment..." page instead of
/// JSON. The only reliable way through is a real WebView: let the
/// user pass the challenge once, take the cf_clearance cookie (bound
/// to that WebView's User-Agent + IP) and replay it on API requests
/// with the exact same User-Agent.
class CloudflareProvider {
  static const MethodChannel _channel = MethodChannel('iwrqk/cloudflare');
  static const String _cookieKey = 'cfClearanceCookie';
  static const String _uaKey = 'cfClearanceUserAgent';

  static String? _cookie;
  static String? _userAgent;
  static Future<bool>? _solving;

  static String? get cookie {
    _cookie ??= _read(_cookieKey);
    return _cookie;
  }

  static String? get userAgent {
    _userAgent ??= _read(_uaKey);
    return _userAgent;
  }

  static String? _read(String key) {
    try {
      final value = GetStorage().read(key);
      return value is String && value.isNotEmpty ? value : null;
    } catch (_) {
      return null;
    }
  }

  static void _save(String cookie, String ua) {
    _cookie = cookie;
    _userAgent = ua;
    try {
      GetStorage().write(_cookieKey, cookie);
      GetStorage().write(_uaKey, ua);
    } catch (_) {}
  }

  static void clear() {
    _cookie = null;
    _userAgent = null;
    try {
      GetStorage().remove(_cookieKey);
      GetStorage().remove(_uaKey);
    } catch (_) {}
  }

  /// True when [response] is a Cloudflare challenge page rather than
  /// a real API payload.
  static bool isChallenge(Response response) {
    final status = response.statusCode ?? 0;
    final mitigated =
        response.headers.value('cf-mitigated')?.toLowerCase() ?? '';
    if (mitigated.contains('challenge')) return true;
    final data = response.data;
    if (data is String) {
      final text = data;
      if (text.contains('challenges.cloudflare.com') ||
          text.contains('_cf_chl_opt') ||
          text.contains('Just a moment') ||
          text.contains('Enable JavaScript and cookies to continue')) {
        return true;
      }
      // Any HTML where JSON/plain-text was expected is a challenge
      // or block page, whatever the status (403/503/...). The API
      // never legitimately returns HTML.
      final t = text.trimLeft().toLowerCase();
      if (t.startsWith('<!doctype html') || t.startsWith('<html')) {
        return true;
      }
      if ((status == 403 || status == 503) && t.startsWith('<')) {
        return true;
      }
    }
    return false;
  }

  /// Open the native WebView challenge solver. Concurrent callers
  /// share one attempt. Returns true when a cf_clearance cookie was
  /// obtained and stored.
  static Future<bool> solve() {
    return _solving ??= _solve().whenComplete(() => _solving = null);
  }

  static Future<bool> _solve() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'solve',
        {'url': 'https://api.iwara.tv/rules'},
      );
      final cookie = result?['cookie']?.toString() ?? '';
      final ua = result?['userAgent']?.toString() ?? '';
      if (cookie.contains('cf_clearance=') && ua.isNotEmpty) {
        _save(cookie, ua);
        return true;
      }
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static const String failureMessage = 'Cloudflare 验证未通过：请在弹出的验证页面完成验证后重试；'
      '若反复出现，请切换网络/代理节点后再试。';
}
