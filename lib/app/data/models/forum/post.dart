import '../json_compat.dart';
import '../user.dart';

class PostModel {
  final String id;
  String body;
  final int replyNum;
  final UserModel user;
  final String createAt;
  String updateAt;

  PostModel({
    required this.id,
    required this.body,
    required this.replyNum,
    required this.user,
    required this.createAt,
    required this.updateAt,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel(
      id: jStr(json['id']),
      body: jStr(json['body']),
      replyNum: jInt(json['replyNum']),
      user: UserModel.fromJson(jMap(json['user'])),
      createAt: jStr(json['createdAt']),
      updateAt: jStr(json['updatedAt']),
    );
  }
}
