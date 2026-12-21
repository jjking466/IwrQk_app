import '../json_compat.dart';
import 'thread.dart';

class ChannelModel {
  String id;
  String group;
  bool locked;
  int numPosts;
  int numThreads;
  ThreadModel? lastThread;

  ChannelModel({
    required this.id,
    required this.group,
    required this.locked,
    required this.numPosts,
    required this.numThreads,
    required this.lastThread,
  });

  factory ChannelModel.fromJson(Map<String, dynamic> json) {
    return ChannelModel(
      id: jStr(json['id']),
      group: jStr(json['group']),
      locked: jBool(json['locked']),
      numPosts: jInt(json['numPosts']),
      numThreads: jInt(json['numThreads']),
      lastThread: json['lastThread'] != null
          ? ThreadModel.fromJson(jMap(json['lastThread']))
          : null,
    );
  }
}
