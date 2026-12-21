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
    if(v is List){ final m=<String,String>{}; for(final e in v){ if(e is Map){ final k=(e['locale']??e['lang']??e['language']??'en').toString(); m[k]=(e['value']??e['text']??e['content']??'').toString(); } } if(m.isNotEmpty) return m; }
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
    return RuleModel(id:(json['id']??json['_id'])?.toString()??'',weight:_int(json['weight']),title:_localized(json['title']??json['name']),body:_localized(json['body']??json['content']??json['description']),createdAt:_date(json['createdAt']),updatedAt:_date(json['updatedAt']));
  }
  Map<String,dynamic> toJson()=>{'id':id,'weight':weight,'title':title,'body':body,'createdAt':createdAt.toIso8601String(),'updatedAt':updatedAt.toIso8601String()};
}
