import 'json_compat.dart';
import 'account/notifications/settings.dart';
import 'profile.dart';
import 'tag.dart';
import 'user.dart';

class AppUserModel {
  UserModel user;
  List<TagModel> tagBlacklist;
  ProfileModel profile;
  NotificationsSettings notifications;

  AppUserModel({
    required this.user,
    required this.tagBlacklist,
    required this.profile,
    required this.notifications,
  });

  factory AppUserModel.fromJson(Map<String, dynamic> json) {
    return AppUserModel(
      user: UserModel.fromJson(jMap(json['user'])),
      tagBlacklist: jList(json['tagBlacklist']).map((x) => TagModel.fromJson(jMap(x))).toList(),
      profile: ProfileModel.fromJson(jMap(json['profile'])),
      notifications: NotificationsSettings.fromJson(jMap(json['notifications'])),
    );
  }

  Map<String, dynamic> toJson() => {
        "user": user.toJson(),
        "tagBlacklist": List<dynamic>.from(tagBlacklist.map((x) => x.toJson())),
        "profile": profile.toJson(),
        "notifications": notifications.toJson(),
      };
}
