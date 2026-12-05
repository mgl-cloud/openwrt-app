class RouterProfile {
  const RouterProfile({
    required this.id,
    required this.name,
    required this.url,
    required this.username,
    required this.password,
  });

  final String id;
  final String name;
  final String url;
  final String username;
  final String password;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'username': username,
        'password': password,
      };

  factory RouterProfile.fromJson(Map<String, dynamic> json) => RouterProfile(
        id: json['id'] as String,
        name: json['name'] as String,
        url: json['url'] as String,
        username: json['username'] as String,
        password: json['password'] as String,
      );
}
