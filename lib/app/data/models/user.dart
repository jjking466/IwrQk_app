import 'json_compat.dart';
import '../../const/iwara.dart';
import 'image.dart';

class UserModel {
  String id;
  String name;
  String username;
  String status;
  String role;
  bool followedBy;
  bool following;
  bool friend;
  bool premium;
  String? seenAt;
  ImageModel? avatar;
  String createdAt;
  String updatedAt;

  UserModel({
    required this.id,
    required this.name,
    required this.username,
    required this.status,
    required this.role,
    required this.followedBy,
    required this.following,
    required this.friend,
    required this.premium,
    this.seenAt,
    this.avatar,
    required this.createdAt,
    required this.updatedAt,
  });

  String get avatarUrl {
    if (avatar == null) return IwaraConst.defaultAvatarUrl;

    bool animated = avatar!.mime == "image/gif" ||
        avatar!.mime == "image/webp" ||
        avatar!.mime == "image/apng";

    if (animated) {
      return avatar!.getOriginalUrl();
    }

    return IwaraConst.avatarUrl
        .replaceFirst("{id}", avatar!.id)
        .replaceFirst("{name}", avatar!.name!);
  }

  String get avatarOriginalUrl {
    if (avatar == null) return IwaraConst.defaultAvatarUrl;

    return avatar!.getOriginalUrl();
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: jStr(json['id']),
      name: jStr(json['name']),
      username: jStr(json['username']),
      status: jStr(json['status']),
      role: jStr(json['role']),
      followedBy: jBool(json['followedBy']),
      following: jBool(json['following']),
      friend: jBool(json['friend']),
      premium: jBool(json['premium']),
      seenAt: jStrOrNull(json['seenAt']),
      avatar:
          json['avatar'] != null ? ImageModel.fromJson(jMap(json['avatar'])) : null,
      createdAt: jStr(json['createdAt']),
      updatedAt: jStr(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'username': username,
      'status': status,
      'role': role,
      'followedBy': followedBy,
      'following': following,
      'friend': friend,
      'premium': premium,
      'seenAt': seenAt,
      'avatar': avatar?.toJson(),
      'createdAt': createdAt,
      'updatedAt': updatedAt
    };
  }
}
