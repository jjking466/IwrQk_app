import '../../json_compat.dart';
class NotificationsCountsModel {
  int messages;
  int notifications;
  int friendRequests;

  NotificationsCountsModel({
    required this.messages,
    required this.notifications,
    required this.friendRequests,
  });

  int get total => messages + notifications + friendRequests;

  factory NotificationsCountsModel.fromJson(Map<String, dynamic> json) {
    return NotificationsCountsModel(
      messages: jInt(json['messages']),
      notifications: jInt(json['notifications']),
      friendRequests: jInt(json['friendRequests']),
    );
  }

  Map<String, dynamic> toJson() => {
        "messages": messages,
        "notifications": notifications,
        "friendRequests": friendRequests,
      };
}
