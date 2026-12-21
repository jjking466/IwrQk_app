import 'json_compat.dart';
class ResolutionSourceModel {
  final String view;
  final String download;

  ResolutionSourceModel({
    required this.view,
    required this.download,
  });

  String get viewUrl => "https:$view";

  String get downloadUrl => "https:$download";

  factory ResolutionSourceModel.fromJson(Map<String, dynamic> json) {
    return ResolutionSourceModel(
      view: jStr(json['view']),
      download: jStr(json['download']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'view': view,
      'download': download,
    };
  }
}

class ResolutionModel {
  final String name;
  final ResolutionSourceModel src;

  ResolutionModel({
    required this.name,
    required this.src,
  });

  factory ResolutionModel.fromJson(Map<String, dynamic> json) {
    return ResolutionModel(
      name: jStr(json['name']),
      src: ResolutionSourceModel.fromJson(jMap(json['src'])),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'src': src.toJson(),
    };
  }
}
