import '../json_compat.dart';
import '../../../const/iwara.dart';
import '../../../utils/crypto_util.dart';
import '../file.dart';
import '../tag.dart';
import '../user.dart';
import 'media.dart';

class VideoModel extends MediaModel {
  int thumbnail;
  bool private;
  String? embedUrl;
  FileModel? file;
  String? fileUrl;

  VideoModel({
    required super.id,
    required super.slug,
    required super.title,
    required super.body,
    required super.status,
    required super.rating,
    required super.unlisted,
    required super.liked,
    required super.numLikes,
    required super.numViews,
    required super.numComments,
    required super.customThumbnail,
    required super.user,
    required super.tags,
    required super.createdAt,
    required super.updatedAt,
    required this.thumbnail,
    required this.private,
    required this.embedUrl,
    required this.file,
    required this.fileUrl,
  });

  factory VideoModel.fromJson(Map<String, dynamic> json) {
    return VideoModel(
      id: jStr(json['id']),
      slug: jStrOrNull(json['slug']),
      title: jStr(json['title']),
      body: jStrOrNull(json['body']),
      status: jStrOrNull(json['status']),
      rating: jStr(json['rating']),
      unlisted: jBoolOrNull(json['unlisted']),
      liked: jBool(json['liked']),
      numLikes: jInt(json['numLikes']),
      numViews: jInt(json['numViews']),
      numComments: jInt(json['numComments']),
      customThumbnail: json['customThumbnail'] != null
          ? FileModel.fromJson(jMap(json['customThumbnail']))
          : null,
      user: UserModel.fromJson(jMap(json['user'])),
      tags: jList(json['tags']).map((tag) => TagModel.fromJson(jMap(tag))).toList(),
      createdAt: jStr(json['createdAt']),
      updatedAt: jStr(json['updatedAt']),
      thumbnail: jInt(json['thumbnail']),
      private: jBool(json['private']),
      embedUrl: jStrOrNull(json['embedUrl']),
      file: json['file'] != null ? FileModel.fromJson(jMap(json['file'])) : null,
      fileUrl: jStrOrNull(json['fileUrl']),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    var json = super.toJson();
    json.addAll({
      'thumbnail': thumbnail,
      'private': private,
      'embedUrl': embedUrl,
      'file': file?.toJson(),
      'fileUrl': fileUrl,
    });
    return json;
  }

  @override
  bool hasCover() {
    bool flag = false;
    if (file != null) {
      flag = true;
    } else {
      if (customThumbnail != null) {
        flag = true;
      } else {
        if (embedUrl != null) {
          if (embedUrl!.contains("youtu")) {
            flag = true;
          }
        }
      }
    }
    return flag;
  }

  @override
  String getCoverUrl() {
    if (customThumbnail != null) {
      return IwaraConst.imageCoverUrl
          .replaceFirst("{id}", customThumbnail!.id)
          .replaceFirst("{name}", customThumbnail!.name!);
    } else {
      if (embedUrl == null) {
        return IwaraConst.videoCoverUrl
            .replaceFirst('{id}', file!.id)
            .replaceFirst("{num}", thumbnail.toString().padLeft(2, '0'));
      } else if (embedUrl!.contains("youtu")) {
        RegExp regExp = RegExp(
            r"(?:youtube\.com\/.*[?&]v=|youtu\.be\/)([a-zA-Z0-9_-]{11})");
        var match = regExp.firstMatch(embedUrl!);
        if (match != null) {
          var videoIdWithPrefix = match.group(0)!;
          var youtubeId =
              videoIdWithPrefix.split("/").last.replaceAll("watch?v=", "");
          return IwaraConst.youtubeCoverUrl.replaceFirst('{id}', youtubeId);
        }
      }
    }

    return "";
  }

  String getXVerison() {
    var vid =
        RegExp(r'file/(\w+-\w+-\w+-\w+-\w+)\?').firstMatch(fileUrl!)?.group(1);
    var expires = RegExp(r'expires=(\d+)').firstMatch(fileUrl!)?.group(1);

    return CryptoUtil.getHash('${vid}_${expires}_${IwaraConst.salt}');
  }
}
