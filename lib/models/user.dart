/// 用户 / 好友基础信息。
class User {
  const User({
    required this.id,
    required this.name,
    this.online = false,
    this.signature,
  });

  final String id;
  final String name;
  final bool online;
  final String? signature;

  /// 无头像图片时用首个字符做圆形头像。
  String get initial => name.isEmpty ? '?' : name.charactersFirst;

  User copyWith({String? name, bool? online, String? signature}) {
    return User(
      id: id,
      name: name ?? this.name,
      online: online ?? this.online,
      signature: signature ?? this.signature,
    );
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '未知用户',
      online: json['online'] == true,
      signature: json['signature']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'online': online,
    if (signature != null) 'signature': signature,
  };
}

extension _FirstChar on String {
  String get charactersFirst {
    // 取第一个字符（兼容中文与 emoji 的常见场景）。
    return substring(0, 1).toUpperCase();
  }
}
