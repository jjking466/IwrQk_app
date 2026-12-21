import 'dart:convert';

/// Iwara API responses may now arrive as a JSON string (possibly
/// double-encoded), a plain-text string, a List or a Map depending on the
/// endpoint. These helpers normalize every shape so parsers never crash
/// with "type 'String' is not a subtype of type 'int' of 'index'".
dynamic decodeJson(dynamic value) {
  dynamic current = value;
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

Map<String, dynamic> jMap(dynamic value) {
  final decoded = decodeJson(value);
  if (decoded is Map) {
    return Map<String, dynamic>.from(
        decoded.map((k, v) => MapEntry(k.toString(), v)));
  }
  if (decoded is List && decoded.isNotEmpty) return jMap(decoded.first);
  return <String, dynamic>{};
}

String jStr(dynamic value, [String fallback = '']) {
  final decoded = decodeJson(value);
  if (decoded == null) return fallback;
  if (decoded is Map) {
    for (final key in ['id', 'name', 'title', 'value', 'message', 'url']) {
      if (decoded[key] != null) return decoded[key].toString();
    }
    return fallback;
  }
  if (decoded is List) {
    return decoded.isEmpty ? fallback : jStr(decoded.first, fallback);
  }
  return decoded.toString();
}

String? jStrOrNull(dynamic value) {
  if (value == null) return null;
  final text = jStr(value);
  return text.isEmpty ? null : text;
}

int jInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is bool) return value ? 1 : 0;
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.toInt() ?? fallback;
  }
  return fallback;
}

int? jIntOrNull(dynamic value) => value == null ? null : jInt(value);

bool jBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    return ['true', '1', 'yes'].contains(value.toLowerCase());
  }
  return fallback;
}

bool? jBoolOrNull(dynamic value) => value == null ? null : jBool(value);

List<dynamic> jList(dynamic value) {
  final decoded = decodeJson(value);
  if (decoded is List) return decoded;
  if (decoded is Map) {
    for (final key in ['results', 'data', 'items', 'list', 'threads']) {
      if (decoded[key] is List) return decoded[key] as List;
    }
    return decoded.values.toList();
  }
  if (decoded == null) return [];
  return [decoded];
}
