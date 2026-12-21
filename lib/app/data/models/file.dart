import 'json_compat.dart';
class FileModel {
  String id;
  String? path;
  String? name;
  int? duration;
  int? numThumbnails;
  String? createdAt;
  String? updatedAt;

  FileModel({
    required this.id,
    this.path,
    this.name,
    this.duration,
    this.numThumbnails,
    this.createdAt,
    this.updatedAt,
  });

  factory FileModel.fromJson(Map<String, dynamic> json) {
    return FileModel(
      id: jStr(json['id']),
      path: jStrOrNull(json['path']),
      name: jStrOrNull(json['name']),
      duration: jIntOrNull(json['duration']),
      numThumbnails: jIntOrNull(json['numThumbnails']),
      createdAt: jStrOrNull(json['createdAt']),
      updatedAt: jStrOrNull(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'path': path,
      'name': name,
      'duration': duration,
      'numThumbnails': numThumbnails,
      'createdAt': createdAt,
      'updatedAt': updatedAt
    };
  }
}
