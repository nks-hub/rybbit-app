class OrgMember {
  final String userId;
  final String? email;
  final String? name;
  final String role;

  const OrgMember({
    required this.userId,
    this.email,
    this.name,
    required this.role,
  });

  factory OrgMember.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;

    return OrgMember(
      userId: json['user_id'] as String? ??
          json['userId'] as String? ??
          json['id'] as String? ??
          '',
      email: (user?['email'] ?? json['email']) as String?,
      name: (user?['name'] ?? json['name']) as String?,
      role: json['role'] as String? ?? 'member',
    );
  }
}
