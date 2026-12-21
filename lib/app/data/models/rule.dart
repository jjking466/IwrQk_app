class RuleModel {
  final String id;
  final int weight;
  final Map<String, String> title;
  final Map<String, String> body;
  final DateTime createdAt;
  final DateTime updatedAt;
  RuleModel({required this.id,required this.weight,required this.title,required this.body,required this.createdAt,required this.updatedAt});
  static Map<String,String> _localized(dynamic v){
    if(v is Map) return v.map((k,val)=>MapEntry(k.toString(),val?.toString()??''));
    if(v is String) return {'en':v};
    return {'en':''};
  }
  static int _int(dynamic v){
    if(v is int) return v;
    if(v is num) return v.toInt();
    return int.tryParse(v?.toString()??'')??0;
  }
  static DateTime _date(dynamic v){
    if(v is String) return DateTime.tryParse(v)??DateTime.fromMillisecondsSinceEpoch(0);
    if(v is num) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
  factory RuleModel.fromJson(Map<String,dynamic> json){
    return RuleModel(id:json['id']?.toString()??'',weight:_int(json['weight']),title:_localized(json['title']),body:_localized(json['body']),createdAt:_date(json['createdAt']),updatedAt:_date(json['updatedAt']));
  }
  Map<String,dynamic> toJson()=>{'id':id,'weight':weight,'title':title,'body':body,'createdAt':createdAt.toIso8601String(),'updatedAt':updatedAt.toIso8601String()};
}
