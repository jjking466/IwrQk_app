import 'json_compat.dart';
import '../../const/iwara.dart';
import 'file.dart';

class ImageModel extends FileModel {
  bool? animatedPreview;
  String? mime;

  ImageModel({
    required String id,
    this.animatedPreview,
    this.mime,
    String? path,
    String? name,
    int? duration,
    int? numThumbnails,
    String? createdAt,
    String? updatedAt,
  }) : super(
          id: id,
          path: path,
          name: name,
          duration: duration,
          numThumbnails: numThumbnails,
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

  factory ImageModel.fromJson(Map<String, dynamic> json) {
    return ImageModel(
      id: jStr(json['id']),
      animatedPreview: jBoolOrNull(json['animatedPreview']),
      mime: jStrOrNull(json['mime']),
      path: jStrOrNull(json['path']),
      name: jStrOrNull(json['name']),
      duration: jIntOrNull(json['duration']),
      numThumbnails: jIntOrNull(json['numThumbnails']),
      createdAt: jStrOrNull(json['createdAt']),
      updatedAt: jStrOrNull(json['updatedAt']),
    );
  }

  String getOriginalUrl() {
    return IwaraConst.originalFileUrl
        .replaceFirst("{id}", id)
        .replaceFirst("{name}", name!);
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'animatedPreview': animatedPreview,
      'mime': mime,
      'path': path,
      'name': name,
      'duration': duration,
      'numThumbnails': numThumbnails,
      'createdAt': createdAt,
      'updatedAt': updatedAt
    };
  }
}
