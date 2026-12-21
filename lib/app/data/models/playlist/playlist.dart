import '../json_compat.dart';
class PlaylistModel {
  String id;
  String title;
  int numVideos;

  PlaylistModel({
    required this.id,
    required this.title,
    required this.numVideos,
  });

  factory PlaylistModel.fromJson(Map<String, dynamic> json) {
    return PlaylistModel(
      id: jStr(json['id']),
      title: jStr(json['title']),
      numVideos: jInt(json['numVideos']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'numVideos': numVideos,
    };
  }
}
