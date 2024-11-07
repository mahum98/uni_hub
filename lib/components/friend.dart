class Friend {
  String username;
  String email;

  Friend({
    required this.username,
    required this.email,
  });

  // Convert friend to map
  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'email': email,
    };
  }
  // Factory method to create a Friend from a Firebase map
  factory Friend.fromMap(Map<String, dynamic> map) {
    return Friend(
      username: map['username'],
      email: map['email'],
    );
  }
}
