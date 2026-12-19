class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    this.username,
    this.gender,
    this.preferredLanguage,
    this.timezone,
    this.avatarStoragePath,
    this.emailVerifiedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String? username;
  final String? gender;
  final String? preferredLanguage;
  final String? timezone;
  final String? avatarStoragePath;
  final DateTime? emailVerifiedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserProfile.fromJson(Object? value) {
    final json = _jsonMap(value);
    return UserProfile(
      id: _requiredString(json, 'id'),
      email: _requiredString(json, 'email'),
      fullName: _requiredString(json, 'fullName'),
      username: _nullableString(json, 'username'),
      gender: _nullableString(json, 'gender'),
      preferredLanguage: _nullableString(json, 'preferredLanguage'),
      timezone: _nullableString(json, 'timezone'),
      avatarStoragePath: _nullableString(json, 'avatarStoragePath'),
      emailVerifiedAt: _nullableDate(json, 'emailVerifiedAt'),
      createdAt: _nullableDate(json, 'createdAt'),
      updatedAt: _nullableDate(json, 'updatedAt'),
    );
  }
}

Map<String, dynamic> _jsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Expected an object in profile response');
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('Missing string field "$key" in profile response');
}

String? _nullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  throw FormatException('Invalid string field "$key" in profile response');
}

DateTime? _nullableDate(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String) {
    return DateTime.tryParse(value) ??
        (throw FormatException(
          'Invalid date field "$key" in profile response',
        ));
  }
  throw FormatException('Invalid date field "$key" in profile response');
}
