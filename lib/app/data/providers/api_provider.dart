import 'dart:convert';

import '../enums/result.dart';
import '../enums/types.dart';
import '../models/account/friend_request.dart';
import '../models/app_user.dart';
import '../models/comment.dart';
import '../models/account/conversations/conversation.dart';
import '../models/account/conversations/message.dart';
import '../models/forum/channel.dart';
import '../models/forum/post.dart';
import '../models/forum/thread.dart';
import '../models/media/image.dart';
import '../models/media/media.dart';
import '../models/media/video.dart';
import '../models/account/notifications/counts.dart';
import '../models/playlist/light_playlist.dart';
import '../models/playlist/playlist.dart';
import '../models/profile.dart';
import '../models/resolution.dart';
import '../models/rule.dart';
import '../models/tag.dart';
import '../models/json_compat.dart';
import '../models/user.dart';
import 'network/network_provider.dart';

class ApiProvider {
  static NetworkProvider networkProvider = NetworkProvider();

  // ---- Unified response-shape compatibility -------------------------------
  // The Iwara API may return a Map, a List, a JSON string (possibly
  // double-encoded) or a plain-text string for any endpoint. Every parser
  // below goes through these helpers instead of indexing value.data
  // directly, which crashed with
  // "type 'String' is not a subtype of type 'int' of 'index'".

  static Map<String, dynamic> _mapOf(dynamic data) {
    final decoded = decodeJson(data);
    if (decoded is Map) {
      final map = jMap(decoded);
      // Unwrap {data: {...}} / {result: {...}} envelopes when the payload
      // itself is the object the caller wants.
      for (final key in ['data', 'result']) {
        final inner = decodeJson(map[key]);
        if (inner is Map &&
            !map.containsKey('results') &&
            !map.containsKey('count') &&
            (inner.containsKey('id') ||
                inner.containsKey('user') ||
                inner.containsKey('title'))) {
          return jMap(inner);
        }
      }
      return map;
    }
    return jMap(decoded);
  }

  static dynamic _field(dynamic data, String key) {
    final decoded = decodeJson(data);
    if (decoded is Map) {
      if (decoded[key] != null) return decodeJson(decoded[key]);
      for (final wrap in ['data', 'result']) {
        final inner = decodeJson(decoded[wrap]);
        if (inner is Map && inner[key] != null) {
          return decodeJson(inner[key]);
        }
      }
    }
    if (decoded is List && decoded.isNotEmpty) {
      return _field(decoded.first, key);
    }
    return null;
  }

  static String? _messageOf(dynamic data) {
    final decoded = decodeJson(data);
    if (decoded is String) {
      final text = decoded.trim();
      return text.isEmpty ? null : text;
    }
    if (decoded is List) {
      for (final item in decoded) {
        final message = _messageOf(item);
        if (message != null) return message;
      }
      return null;
    }
    if (decoded is Map) {
      // A payload that carries real data is a success even if it also
      // carries a human-readable message.
      final hasPayload = ['results', 'count', 'id', 'token', 'accessToken',
              'user', 'thread', 'threads']
          .any((key) => decoded[key] != null);
      for (final key in ['message', 'error', 'detail']) {
        final value = decoded[key];
        if (value is String && value.trim().isNotEmpty) {
          final lower = value.trim().toLowerCase();
          if (['success', 'ok', 'successful'].contains(lower)) return null;
          if (hasPayload && !lower.startsWith('errors.')) return null;
          return value;
        }
        if (value is Map || value is List) {
          final nested = _messageOf(value);
          if (nested != null) return nested;
        }
      }
      final errors = decoded['errors'];
      if (errors is List && errors.isNotEmpty) {
        final messages = <String>[];
        for (final error in errors) {
          final message = _messageOf(error);
          if (message != null) messages.add(message);
        }
        if (messages.isNotEmpty) return messages.join('\n');
      } else if (errors is Map || errors is String) {
        final nested = _messageOf(errors);
        if (nested != null) return nested;
      }
      for (final wrap in ['data', 'result']) {
        final inner = decodeJson(decoded[wrap]);
        if (inner is String || inner is Map) {
          final nested = _messageOf(inner);
          if (nested != null) return nested;
        }
      }
    }
    return null;
  }

  static List<dynamic> _resultsOf(dynamic data) {
    final decoded = decodeJson(data);
    if (decoded is List) return decoded;
    if (decoded is Map) {
      for (final key in ['results', 'threads', 'data', 'items', 'list']) {
        final value = decodeJson(decoded[key]);
        if (value is List) return value;
        if (value is Map) {
          final nested = _resultsOf(value);
          if (nested.isNotEmpty) return nested;
          return value.values.toList();
        }
      }
      if (decoded.containsKey('id') || decoded.containsKey('title')) {
        return [decoded];
      }
    }
    return [];
  }

  static int _countOf(dynamic data) {
    final decoded = decodeJson(data);
    if (decoded is List) return decoded.length;
    if (decoded is Map) {
      for (final key in ['count', 'total', 'totalCount']) {
        if (decoded[key] != null) return jInt(decoded[key]);
      }
      for (final wrap in ['data', 'result']) {
        final inner = decodeJson(decoded[wrap]);
        if (inner is Map) {
          final nested = _countOf(inner);
          if (nested != 0) return nested;
        }
      }
      return _resultsOf(decoded).length;
    }
    return jInt(decoded);
  }

  static bool _looksLikeToken(String text) {
    final parts = text.trim().split('.');
    return parts.length == 3 &&
        parts.every((part) =>
            part.length >= 8 &&
            RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(part));
  }

  static String? _tokenOf(dynamic data, List<String> keys,
      [dynamic headers]) {
    final decoded = decodeJson(data);
    if (decoded is String) {
      final text = decoded.trim();
      return _looksLikeToken(text) ? text : null;
    }
    if (decoded is List) {
      for (final item in decoded) {
        final token = _tokenOf(item, keys);
        if (token != null) return token;
      }
      return null;
    }
    if (decoded is Map) {
      for (final key in keys) {
        final value = decoded[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
      for (final value in decoded.values) {
        final nested = _tokenOf(value, keys);
        if (nested != null) return nested;
      }
    }
    if (headers != null) {
      try {
        final map = headers.map as Map;
        for (final key in ['authorization', 'x-token', 'x-access-token']) {
          final values = map[key];
          if (values is List && values.isNotEmpty) {
            var text = values.first.toString().trim();
            if (text.toLowerCase().startsWith('bearer ')) {
              text = text.substring(7).trim();
            }
            if (text.isNotEmpty) return text;
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static String _shapeOf(dynamic data) {
    final decoded = decodeJson(data);
    if (decoded is Map) return 'Map keys=${decoded.keys.join(',')}';
    if (decoded is List) return 'List length=${decoded.length}';
    return '${decoded.runtimeType}';
  }

  static Future<ApiResult<String>> login(String email, String password) async {
    String? message;
    String? token;
    await networkProvider.post("/user/login", data: {
      "email": email,
      "password": password,
    }).then((value) {
      token = _tokenOf(value.data,
          ["token", "accessToken", "access_token", "authToken", "jwt"],
          value.headers);
      if (token == null) {
        message = _messageOf(value.data) ??
            "Unexpected /user/login response (${_shapeOf(value.data)})";
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });
    return ApiResult(
        data: token, success: token != null, message: message);
  }

  static Future<ApiResult<void>> register(
      String captchaId, String email, String attemptedValue) async {
    String? message;
    bool success = false;
    await networkProvider.post("/user/register",
        data: {"email": email},
        headers: {"x-captcha": "$captchaId:$attemptedValue"}).then((value) {
      final errors = _field(value.data, "errors");
      final errorList = errors is List ? errors : const [];
      // Prefer the captcha-specific error when present.
      for (final error in errorList) {
        if (error is Map && error["field"] == "captcha") {
          message = _messageOf(error);
        }
      }
      message ??= errorList.isEmpty ? null : _messageOf(value.data);
      success = errorList.isEmpty &&
          (value.statusCode == null || value.statusCode! < 400);
      if (!success) {
        message ??= _messageOf(value.data) ??
            "Unexpected /user/register response (${_shapeOf(value.data)})";
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });
    return ApiResult(data: null, success: success, message: message);
  }

  static Future<ApiResult<String>> getAccessToken() async {
    String? message;
    String? accessToken;
    await networkProvider.post("/user/token").then((value) {
      accessToken = _tokenOf(value.data,
          ["accessToken", "access_token", "token", "authToken", "jwt"],
          value.headers);
      if (accessToken == null) {
        message = _messageOf(value.data) ??
            "Unexpected /user/token response (${_shapeOf(value.data)})";
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });
    return ApiResult(
        data: accessToken, success: accessToken != null, message: message);
  }

  static Future<ApiResult<List<RuleModel>>> getRules() async {
    String? message;
    List<RuleModel> rules = [];

    await networkProvider.get("/rules").then((value) {
      dynamic data = value.data;
      // /rules may return a JSON string (double-encoded) instead of an object.
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      List<dynamic>? findList(dynamic node, int depth) {
        if (depth > 4) return null;
        if (node is List) return node;
        if (node is Map) {
          for (final key in ["results", "data", "rules", "items", "list"]) {
            final v = node[key];
            if (v is List) return v;
            if (v is Map) {
              // Map keyed by id/language whose values are the rules.
              final vals = v.values.whereType<Map>().toList();
              if (vals.isNotEmpty) return vals;
              final nested = findList(v, depth + 1);
              if (nested != null) return nested;
            }
          }
          // Any other list-valued field, then any nested map.
          for (final v in node.values) {
            if (v is List && v.any((e) => e is Map)) return v;
          }
          for (final v in node.values) {
            final nested = findList(v, depth + 1);
            if (nested != null) return nested;
          }
          // A single rule object.
          if (node.containsKey("title") || node.containsKey("body")) {
            return [node];
          }
        }
        return null;
      }

      // /rules now returns a plain-text string: show it as one rule body.
      if (data is String && data.trim().isNotEmpty) {
        rules.add(RuleModel.fromJson({"title": "规则", "body": data}));
      }
      final list = rules.isEmpty ? findList(data, 0) : null;
      if (list != null) {
        for (var rule in list) {
          if (rule is Map) {
            rules.add(RuleModel.fromJson(Map<String, dynamic>.from(rule)));
          } else if (rule is String) {
            rules.add(RuleModel.fromJson({"title": rule, "body": rule}));
          }
        }
      }
      if (rules.isEmpty) {
        if (data is Map && data["message"] != null) {
          message = data["message"].toString();
        } else {
          // Diagnostic: type + keys only, so a screenshot pinpoints the shape.
          final shape = data is Map
              ? "Map keys=${data.keys.join(',')}"
              : "${data.runtimeType}";
          message = "Unexpected /rules response ($shape)";
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: rules,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<AppUserModel>> getAppUser() async {
    String? message;
    AppUserModel? appUser;
    await networkProvider.get("/user").then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        appUser = AppUserModel.fromJson(_mapOf(value.data));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(data: appUser, success: message == null, message: message);
  }

  static Future<ApiResult<void>> updateAppUser({
    required String userId,
    List<String>? tagBlacklist,
  }) {
    String? message;
    return networkProvider.put("/user/$userId", data: {
      if (tagBlacklist != null) "tagBlacklist": tagBlacklist,
    }).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    }).then(
      (value) => ApiResult(
        data: null,
        success: message == null,
        message: message,
      ),
    );
  }

  static Future<ApiResult<NotificationsCountsModel>>
      getNotificationsCounts() async {
    String? message;
    NotificationsCountsModel? notificationsCounts;
    await networkProvider.get("/user/counts").then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        notificationsCounts = NotificationsCountsModel.fromJson(_mapOf(value.data));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
        data: notificationsCounts, success: message == null, message: message);
  }

  static Future<ApiResult<GroupResult<ConversationModel>>> getConversations(
      String userId, int pageNum) async {
    String? message;
    List<ConversationModel> conversations = [];
    int count = 0;
    await networkProvider.get("/user/$userId/conversations", queryParameters: {
      "page": pageNum,
    }).then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        count = _countOf(value.data);
        for (var conversation in _resultsOf(value.data)) {
          conversations.add(ConversationModel.fromJson(jMap(conversation)));
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(results: conversations, count: count),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<MessageResult>> getMessages(
    String conversationId,
    String before,
  ) async {
    String? message;
    List<MessageModel> messages = [];
    String first = "";
    String last = "";
    int count = 0;

    await networkProvider
        .get("/conversation/$conversationId/messages", queryParameters: {
      "before": before,
    }).then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        count = _countOf(value.data);
        for (var message in _resultsOf(value.data)) {
          messages.add(MessageModel.fromJson(jMap(message)));
        }
        first = jStr(_field(value.data, "first"));
        last = jStr(_field(value.data, "last"));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: MessageResult(
        results: messages,
        first: first,
        last: last,
        count: count,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> sendMessage({
    required String conversationId,
    required String content,
  }) async {
    String? message;

    await networkProvider.post("/conversation/$conversationId/messages",
        data: {"body": content}).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<ProfileModel>> getProfile(String userName) async {
    String? message;
    ProfileModel? profile;
    await networkProvider.get("/profile/$userName").then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        profile = ProfileModel.fromJson(_mapOf(value.data));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });
    return ApiResult(data: profile, success: message == null, message: message);
  }

  static Future<ApiResult<int>> getUsersCount({required String path}) async {
    String? message;
    int? count;
    await networkProvider.get(path, queryParameters: {
      "limit": 1,
    }).then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        count = _countOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });
    return ApiResult(data: count, success: message == null, message: message);
  }

  static Future<ApiResult<GroupResult<CommentModel>>> getComments({
    required String id,
    required String type,
    required int pageNum,
    bool isPreview = false,
  }) async {
    String? message;
    int count = 0;
    List<CommentModel> comments = [];

    await networkProvider.get("/$type/$id/comments",
        queryParameters: {"page": pageNum}).then((value) async {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        count = _countOf(value.data);
        for (var commentJson in _resultsOf(value.data)) {
          CommentModel comment = CommentModel.fromJson(jMap(commentJson));

          if (comment.numReplies > 0 && isPreview) {
            await networkProvider.get("/$type/$id/comments", queryParameters: {
              "parent": comment.id,
              "limit": 2
            }).then((value) {
              if (_messageOf(value.data) != null) {
                throw _messageOf(value.data) ?? "comments request failed";
              }
              for (var child in _resultsOf(value.data)) {
                comment.children.add(CommentModel.fromJson(jMap(child)));
              }
            });
          }

          comments.add(comment);
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: comments,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<CommentModel>>> getReplies({
    required String parentId,
    required String sourceType,
    required String sourceId,
    required int pageNum,
  }) async {
    String? message;
    int count = 0;
    List<CommentModel> comments = [];

    await networkProvider.get("/$sourceType/$sourceId/comments",
        queryParameters: {"parent": parentId, "page": pageNum}).then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        count = _countOf(value.data);
        comments = _resultsOf(value.data)
            .map((e) => CommentModel.fromJson(jMap(e)))
            .toList();
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: comments,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<Object>> getVideo(String id) async {
    String? message;
    Object? data;
    await networkProvider.get("/video/$id").then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
        if (_field(value.data, "data") != null) {
          data = UserModel.fromJson(jMap(_field(_field(value.data, "data"), "user")));
        }
      } else {
        data = VideoModel.fromJson(_mapOf(value.data));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });
    return ApiResult(data: data, success: message == null, message: message);
  }

  static Future<ApiResult<ImageModel>> getImage(String id) async {
    String? message;
    ImageModel? image;
    await networkProvider.get("/image/$id").then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        image = ImageModel.fromJson(_mapOf(value.data));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });
    return ApiResult(data: image, success: message == null, message: message);
  }

  static Future<ApiResult<List<ResolutionModel>>> getVideoResolutions(
      String url, String xversion) async {
    String? message;
    List<ResolutionModel> resolutions = [];

    await networkProvider.getFullUrl(url, headers: {
      "x-version": xversion,
    }).then((value) {
      final list = _resultsOf(value.data);
      if (list.isNotEmpty) {
        resolutions =
            List.from(list.map((e) => ResolutionModel.fromJson(jMap(e))));
      } else {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    List<ResolutionModel> finalResolutions = [];

    for (ResolutionModel resolution in resolutions) {
      if (resolution.name != "preview") {
        finalResolutions.add(resolution);
      }
    }

    return ApiResult(
      data: finalResolutions,
      success: resolutions.isNotEmpty,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<MediaModel>>> getMedia({
    required String path,
    Map<String, dynamic>? queryParameters,
    required MediaType type,
  }) async {
    String? message;
    int count = 0;
    List<MediaModel> media = [];

    await networkProvider
        .get(path, queryParameters: queryParameters)
        .then((value) {
      message = _messageOf(value.data);

      if (message != null) {
        if (message == "errors.notFound") {
          message = null;
          media = [];
          count = 0;
        }
      } else {
        count = _countOf(value.data);
        if (type == MediaType.video) {
          media = _resultsOf(value.data)
              .map((e) => VideoModel.fromJson(jMap(e)))
              .toList();
        } else {
          media = _resultsOf(value.data)
              .map((e) => ImageModel.fromJson(jMap(e)))
              .toList();
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: media,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<MediaModel>>> getFavoriteMedia({
    required MediaType type,
    required int currentPage,
  }) async {
    String? message;
    int count = 0;
    List<MediaModel> media = [];

    String path =
        type == MediaType.video ? "/favorites/videos" : "/favorites/images";

    await networkProvider
        .get(path, queryParameters: {"page": currentPage}).then((value) {
      message = _messageOf(value.data);

      if (message != null) {
        if (message == "errors.notFound") {
          message = null;
          media = [];
          count = 0;
        }
      } else {
        count = _countOf(value.data);
        if (type == MediaType.video) {
          media = _resultsOf(value.data)
              .map((e) => VideoModel.fromJson(jMap(_field(e, "video"))))
              .toList();
        } else {
          media = _resultsOf(value.data)
              .map((e) => ImageModel.fromJson(jMap(_field(e, "image"))))
              .toList();
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: media,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<UserModel>>> getUsers({
    required String path,
    required Map<String, dynamic> queryParameters,
    required UsersSourceType type,
  }) async {
    String? message;
    int count = 0;
    List<UserModel> users = [];

    await networkProvider
        .get(path, queryParameters: queryParameters)
        .then((value) {
      message = _messageOf(value.data);

      if (message != null) {
        if (message == "errors.notFound") {
          message = null;
          users = [];
          count = 0;
        }
      } else {
        count = _countOf(value.data);
        if (type == UsersSourceType.followers) {
          for (var item in _resultsOf(value.data)) {
            users.add(UserModel.fromJson(jMap(_field(item, "follower"))));
          }
        } else if (type == UsersSourceType.following) {
          for (var item in _resultsOf(value.data)) {
            users.add(UserModel.fromJson(jMap(_field(item, "user"))));
          }
        } else if (type == UsersSourceType.search) {
          for (var item in _resultsOf(value.data)) {
            users.add(UserModel.fromJson(jMap(item)));
          }
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: users,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<List<ChannelModel>>> getForumChannels() async {
    String? message;
    List<ChannelModel> channels = [];

    await networkProvider.get("/forum").then((value) {
      final list = _resultsOf(value.data);
      if (list.isNotEmpty) {
        channels = List.from(list.map((e) => ChannelModel.fromJson(jMap(e))));
      } else {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: channels,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<ThreadModel>>> getChannelThreads({
    required String channelName,
    required int pageNum,
  }) async {
    String? message;
    int count = 0;
    List<ThreadModel> threads = [];

    await networkProvider.get("/forum/$channelName",
        queryParameters: {"page": pageNum}).then((value) {
      message = _messageOf(value.data);

      if (message != null) {
        if (message == "errors.notFound") {
          message = null;
          threads = [];
          count = 0;
        }
      } else {
        count = _countOf(value.data);
        threads = List.from(
          _resultsOf(value.data).map(
            (e) => ThreadModel.fromJson(jMap(e)),
          ),
        );
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: threads,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<ThreadModel>> getThread({
    required String channelName,
    required String threadId,
  }) async {
    String? message;
    ThreadModel? thread;

    await networkProvider
        .get("/forum/$channelName/$threadId", queryParameters: {
      "page": 0,
      "limit": 1,
    }).then((value) {
      message = _messageOf(value.data);

      if (message != null) {
        if (message == "errors.notFound") {
          message = null;
        }
      } else {
        thread = ThreadModel.fromJson(jMap(_field(value.data, "thread")));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: thread,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<PostModel>>> getThreadPosts({
    required String channelName,
    required String threadId,
    required int pageNum,
  }) async {
    String? message;
    int count = 0;
    List<PostModel> posts = [];

    await networkProvider.get("/forum/$channelName/$threadId",
        queryParameters: {"page": pageNum}).then((value) {
      message = _messageOf(value.data);

      if (message != null) {
        if (message == "errors.notFound") {
          message = null;
          posts = [];
          count = 0;
        }
      } else {
        count = _countOf(value.data);
        posts = List.from(
          _resultsOf(value.data).map(
            (e) => PostModel.fromJson(jMap(e)),
          ),
        );
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: posts,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> createThread({
    required String channelName,
    required String title,
    required String content,
  }) {
    String? message;

    return networkProvider.post("/forum/$channelName", data: {
      "section": channelName,
      "title": title,
      "body": content,
    }).then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    }).then(
      (value) => ApiResult(
        data: null,
        success: message == null,
        message: message,
      ),
    );
  }

  static Future<ApiResult<void>> sendPost({
    required String threadId,
    required String content,
  }) async {
    String? message;

    await networkProvider.post("/forum/$threadId/reply", data: {
      "body": content,
    }).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> editPost({
    required String id,
    required String content,
  }) async {
    String? message;

    await networkProvider.put("/forum/post/$id", data: {
      "body": content,
    }).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> deletePost({
    required String id,
  }) async {
    String? message;

    await networkProvider.delete("/forum/post/$id").then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<List<TagModel>>> autoCompleteTags(
      {required String keyword}) {
    String? message;
    List<TagModel> tags = [];

    return networkProvider.get("/autocomplete/tags", queryParameters: {
      "query": keyword,
    }).then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        tags = _resultsOf(value.data)
            .map((e) => TagModel.fromJson(jMap(e)))
            .toList();
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    }).then(
      (value) => ApiResult(
        data: tags,
        success: message == null,
        message: message,
      ),
    );
  }

  static Future<ApiResult<List<TagModel>>> searchTags(
      {required String keyword}) {
    String? message;
    List<TagModel> tags = [];

    return networkProvider.get("/tags", queryParameters: {
      "query": keyword,
    }).then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        tags = _resultsOf(value.data)
            .map((e) => TagModel.fromJson(jMap(e)))
            .toList();
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    }).then(
      (value) => ApiResult(
        data: tags,
        success: message == null,
        message: message,
      ),
    );
  }

  static Future<ApiResult<GroupResult<MediaModel>>> searchMedia({
    required String keyword,
    required MediaType type,
    required int pageNum,
    OrderType? orderType,
  }) async {
    String? message;
    int count = 0;
    List<MediaModel> media = [];

    await networkProvider.get("/search", queryParameters: {
      "query": keyword,
      "page": pageNum,
      "type": type.value,
      if (orderType != null) "sort": orderType.value,
    }).then((value) {
      message = _messageOf(value.data);

      if (message != null) {
        if (message == "errors.notFound") {
          message = null;
          media = [];
          count = 0;
        }
      } else {
        count = _countOf(value.data);
        if (type == MediaType.video) {
          media = _resultsOf(value.data)
              .map((e) => VideoModel.fromJson(jMap(e)))
              .toList();
        } else {
          media = _resultsOf(value.data)
              .map((e) => ImageModel.fromJson(jMap(e)))
              .toList();
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: media,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> followUser({
    required String userId,
  }) async {
    String? message;

    await networkProvider.post("/user/$userId/followers").then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> unfollowUser({
    required String userId,
  }) async {
    String? message;

    await networkProvider.delete("/user/$userId/followers").then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<UserModel>>> getFriends({
    required String userId,
    required int pageNum,
  }) async {
    String? message;
    List<UserModel> friends = [];
    int count = 0;
    await networkProvider.get("/user/$userId/friends", queryParameters: {
      "page": pageNum,
    }).then((value) {
      if (_messageOf(value.data) != null) {
        message = _messageOf(value.data);
      } else {
        count = _countOf(value.data);
        for (var friend in _resultsOf(value.data)) {
          friends.add(UserModel.fromJson(jMap(friend)));
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(results: friends, count: count),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> sendFriendRequest({
    required String userId,
  }) async {
    String? message;

    await networkProvider.post("/user/$userId/friends").then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> acceptFriendRequest({
    required String userId,
  }) async {
    String? message;

    await networkProvider.post("/user/$userId/friends").then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> rejectFriendRequest({
    required String userId,
  }) =>
      unfriend(userId: userId);

  static Future<ApiResult<void>> unfriend({
    required String userId,
  }) async {
    String? message;

    await networkProvider.delete("/user/$userId/friends").then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<FriendRelationType>> getFriendRelation({
    required String userId,
  }) async {
    String? message;
    FriendRelationType relationType = FriendRelationType.none;

    await networkProvider.get("/user/$userId/friends/status").then((value) {
      message = _messageOf(value.data);

      if (message == null) {
        switch (jStr(_field(value.data, "status"))) {
          case "none":
            relationType = FriendRelationType.none;
            break;
          case "pending":
            relationType = FriendRelationType.pending;
            break;
          case "friends":
            relationType = FriendRelationType.friended;
            break;
        }
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: relationType,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<FriendRequestModel>>> getFriendRequests({
    required String userId,
    required int pageNum,
  }) async {
    String? message;
    int count = 0;
    List<FriendRequestModel> requests = [];

    await networkProvider
        .get("/user/$userId/friends/requests", queryParameters: {
      "page": pageNum,
    }).then((value) {
      message = _messageOf(value.data);

      if (message == null) {
        count = _countOf(value.data);
        requests = _resultsOf(value.data)
            .map((e) => FriendRequestModel.fromJson(jMap(e)))
            .toList();
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: requests,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> favoriteMedia({
    required String id,
  }) async {
    String? message;

    await networkProvider.post("/video/$id/like").then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> unfavoriteMedia({
    required String id,
  }) async {
    String? message;

    await networkProvider.delete("/video/$id/like").then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> createPlaylist({
    required String title,
  }) async {
    String? message;

    await networkProvider.post("/playlists", data: {
      "title": title,
    }).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> editPlaylistTitle({
    required String playlistId,
    required String title,
  }) async {
    String? message;

    await networkProvider.put("/playlist/$playlistId", data: {
      "title": title,
    }).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<GroupResult<PlaylistModel>>> getPlaylists({
    required String userId,
    required int pageNum,
  }) async {
    String? message;
    int count = 0;
    List<PlaylistModel> playlists = [];

    await networkProvider.get("/playlists", queryParameters: {
      "user": userId,
      "page": pageNum,
    }).then((value) {
      message = _messageOf(value.data);

      if (message == null) {
        count = _countOf(value.data);
        playlists = _resultsOf(value.data)
            .map((e) => PlaylistModel.fromJson(jMap(e)))
            .toList();
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: GroupResult(
        count: count,
        results: playlists,
      ),
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<String>> getPlaylistName({
    required String playlistId,
  }) async {
    String? message;
    String? name;

    await networkProvider.get("/playlist/$playlistId").then((value) {
      message = _messageOf(value.data);

      if (message == null) {
        name = jStr(_field(_field(value.data, "playlist"), "title"));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: name,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<List<LightPlaylistModel>>> getLightPlaylists({
    required String videoId,
  }) async {
    String? message;
    List<LightPlaylistModel> playlists = [];

    await networkProvider.get("/light/playlists", queryParameters: {
      "id": videoId,
    }).then((value) {
      final list = _resultsOf(value.data);
      if (list.isNotEmpty) {
        playlists =
            list.map((e) => LightPlaylistModel.fromJson(jMap(e))).toList();
      } else {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: playlists,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> addToPlaylist({
    required String videoId,
    required String playlistId,
  }) async {
    String? message;

    await networkProvider.post("/playlist/$playlistId/$videoId").then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> removeFromPlaylist({
    required String videoId,
    required String playlistId,
  }) async {
    String? message;

    await networkProvider
        .delete("/playlist/$playlistId/$videoId")
        .then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> sendComment({
    required CommentsSourceType sourceType,
    required String sourceId,
    required String content,
    String? parentId,
  }) async {
    String? message;

    await networkProvider
        .post("/${sourceType.value}/$sourceId/comments", data: {
      "body": content,
      if (parentId != null) "parent": parentId,
    }).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> editComment({
    required String id,
    required String content,
  }) async {
    String? message;

    await networkProvider.put("/comment/$id", data: {
      "body": content,
    }).then((value) {
      message = _messageOf(value.data);
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<void>> deleteComment({
    required String id,
  }) async {
    String? message;

    await networkProvider.delete("/comment/$id").then((value) {
      if (value.data != null) {
        message = _messageOf(value.data);
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: null,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<String>> getMigrationUserName({
    required String oldUserName,
  }) async {
    String? message;
    String? newUserName;

    await networkProvider
        .get("/migration/lookup/user/$oldUserName")
        .then((value) {
      message = _messageOf(value.data);

      if (message == null) {
        newUserName = jStr(_field(value.data, "url")).split("/").last;
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: newUserName,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<String>> getMigrationThreadUrl({
    required String oldThreadTitle,
  }) async {
    String? message;
    String? newThreadUrl;

    await networkProvider
        .get("/migration/lookup/forum/$oldThreadTitle")
        .then((value) {
      message = _messageOf(value.data);

      if (message == null) {
        newThreadUrl = jStr(_field(value.data, "url"));
      }
    }).catchError((e, stackTrace) {
      message = e.toString();
    });

    return ApiResult(
      data: newThreadUrl,
      success: message == null,
      message: message,
    );
  }

  static Future<ApiResult<int?>> getFileSize(String url) async {
    try {
      int? size;
      await networkProvider
          .getFullUrl(url, headers: {"range": "bytes=0-1"}).then((value) {
        size = int.parse((value.headers.map["content-range"]![0])
            .split("/")
            .last
            .replaceAll(" ", ""));
      });
      return ApiResult(data: size, success: size != null);
    } catch (e) {
      return ApiResult(data: null, success: false, message: e.toString());
    }
  }
}
