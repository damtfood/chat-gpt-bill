/// The signed-in user together with the permissions of their role.
class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.roleName,
    required this.permissions,
  });

  final int id;
  final String username;
  final String fullName;
  final String roleName;
  final Set<String> permissions;

  bool can(String permission) => permissions.contains(permission);
}
