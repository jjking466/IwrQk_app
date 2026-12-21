import '../json_compat.dart';
import '../user.dart';
import 'post.dart';

class ThreadModel {
  final String id;
  final String createdAt;
  final String title;
  final UserModel user;
  final int numPosts;
  final int numViews;
  final bool locked;
  final bool sticky;
  PostModel? lastPost;

  ThreadModel({
    required this.id,
    required this.createdAt,
    required this.title,
    required this.user,
    required this.numPosts,
    required this.numViews,
    required this.sticky,
    required this.locked,
  });

  factory ThreadModel.fromJson(Map<String, dynamic> json) {
    return ThreadModel(
      id: jStr(json['id']),
      createdAt: jStr(json['createdAt']),
      title: jStr(json['title']),
      user: UserModel.fromJson(jMap(json['user'])),
      numPosts: jInt(json['numPosts']),
      numViews: jInt(json['numViews']),
      sticky: jBool(json['sticky']),
      locked: jBool(json['locked']),
    );
  }
}
