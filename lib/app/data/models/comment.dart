import 'json_compat.dart';
import 'user.dart';

class CommentModel {
  String id;
  String body;
  int numReplies;
  String createdAt;
  String updatedAt;
  UserModel user;

  // LOCAL
  List<CommentModel> children = [];

  CommentModel({
    required this.id,
    required this.body,
    required this.numReplies,
    required this.createdAt,
    required this.updatedAt,
    required this.user,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      id: jStr(json['id']),
      body: jStr(json['body']),
      numReplies: jInt(json['numReplies']),
      createdAt: jStr(json['createdAt']),
      updatedAt: jStr(json['updatedAt']),
      user: UserModel.fromJson(jMap(json['user'])),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'body': body,
      'numReplies': numReplies,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'user': user.toJson(),
    };
  }
}
