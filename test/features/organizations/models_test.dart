import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/features/organizations/data/models.dart';

void main() {
  test('reads name and email nested under user', () {
    final member = OrgMember.fromJson({
      'id': 'member-1',
      'role': 'admin',
      'userId': 'user-1',
      'user': {'id': 'user-1', 'name': 'Jane Doe', 'email': 'jane@example.com'},
    });

    expect(member.userId, 'user-1');
    expect(member.name, 'Jane Doe');
    expect(member.email, 'jane@example.com');
  });

  test('falls back to flat fields', () {
    final member = OrgMember.fromJson(
        {'userId': 'user-1', 'name': 'Jane Doe', 'email': 'jane@example.com'});

    expect(member.name, 'Jane Doe');
    expect(member.email, 'jane@example.com');
    expect(member.role, 'member');
  });
}
