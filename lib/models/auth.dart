class User {
  String code;
  String username;
  String name;
  String email;
  String password;
  String confirmPassword;
  bool isActive;
  List<String> roles;
  int locationId;

  User({
    required this.code,
    required this.username,
    required this.name,
    required this.email,
    required this.password,
    required this.confirmPassword,
    required this.isActive,
    required this.roles,
    required this.locationId,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
    code: json["code"],
    username: json["username"],
    name: json["name"],
    email: json["email"],
    password: json["password"],
    confirmPassword: json["confirm_password"],
    isActive: json["is_active"],
    roles: List<String>.from(json["roles"].map((x) => x)),
    locationId: json["location_id"],
  );

  Map<String, dynamic> toJson() => {
    "code": code,
    "username": username,
    "name": name,
    "email": email,
    "password": password,
    "confirm_password": confirmPassword,
    "is_active": isActive,
    "roles": List<dynamic>.from(roles.map((x) => x)),
    "location_id": locationId,
  };
}
