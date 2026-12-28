class UserModel {
  final int? id;
  final String? name;
  final String? mobile;
  final String? email;
  final String? profilePhoto;

  UserModel({this.id, this.name, this.mobile, this.email, this.profilePhoto});

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'],
      name: json['name'],
      mobile: json['mobile'] ?? json['phone'],
      email: json['email'],
      profilePhoto: json['profile_photo'] ?? json['avatar'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'mobile': mobile,
    'email': email,
    'profile_photo': profilePhoto,
  };
}