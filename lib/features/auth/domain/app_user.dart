/// The three roles of the restaurant application.
enum UserRole {
  owner,
  cashier,
  chef;

  String get label => switch (this) {
    UserRole.owner => 'Owner',
    UserRole.cashier => 'Cashier',
    UserRole.chef => 'Chef',
  };

  static UserRole fromName(Object? value) {
    return UserRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => UserRole.cashier,
    );
  }
}

class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.active = true,
    this.createdAt,
    this.fcmToken,
  });

  final String uid;
  final String name;
  final String email;
  final UserRole role;
  final bool active;
  final DateTime? createdAt;
  final String? fcmToken;

  bool get isOwner => role == UserRole.owner;
  bool get isCashier => role == UserRole.cashier;
  bool get isChef => role == UserRole.chef;

  AppUser copyWith({String? name, UserRole? role, bool? active, String? fcmToken}) {
    return AppUser(
      uid: uid,
      name: name ?? this.name,
      email: email,
      role: role ?? this.role,
      active: active ?? this.active,
      createdAt: createdAt,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'name': name,
    'email': email,
    'role': role.name,
    'active': active,
    'createdAt': createdAt?.toIso8601String(),
    'fcmToken': fcmToken,
  };

  factory AppUser.fromJson(Map<String, dynamic> json, {String? uid}) {
    return AppUser(
      uid: uid ?? (json['uid'] as String? ?? ''),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: UserRole.fromName(json['role']),
      active: json['active'] as bool? ?? true,
      createdAt: parseDate(json['createdAt']),
      fcmToken: json['fcmToken'] as String?,
    );
  }
}

/// Parses dates stored as ISO strings (Local Mode) or Firestore Timestamps.
DateTime? parseDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  // Firestore Timestamp exposes toDate().
  try {
    final dynamic dynamicValue = value;
    final converted = dynamicValue.toDate();
    if (converted is DateTime) return converted;
  } catch (_) {
    // Not a timestamp-like value.
  }
  return null;
}
