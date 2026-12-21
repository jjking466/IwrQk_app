import '../../json_compat.dart';
class NotificationsSettings {
  bool mention;
  bool reply;
  bool comment;

  NotificationsSettings({
    required this.mention,
    required this.reply,
    required this.comment,
  });

  factory NotificationsSettings.fromJson(Map<String, dynamic> json) =>
      NotificationsSettings(
        mention: jBool(json["mention"]),
        reply: jBool(json["reply"]),
        comment: jBool(json["comment"]),
      );

  Map<String, dynamic> toJson() => {
        "mention": mention,
        "reply": reply,
        "comment": comment,
      };
}
