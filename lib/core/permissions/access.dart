/// Client-side mirror of `src/lib/products.ts` + `hasPermission()`.
///
/// This only decides what to *show*. Every API still checks the permission
/// and the workspace's products on the server, so hiding a button here is a
/// courtesy, never the security boundary.
class Access {
  const Access({required this.permissions, required this.products});

  final Set<String> permissions;
  final Set<String> products;

  static const empty = Access(permissions: {}, products: {});

  /// Modules every workspace has whatever it bought (products.ts CORE_PERMISSION_MODULES).
  static const _coreModules = {'users', 'roles', 'audit-logs', 'settings', 'storage', 'approvals', 'approval-groups'};

  bool get isOwner => permissions.contains('*');
  bool get hasErp => products.contains('ERP');
  bool get hasHrms => products.contains('HRMS');

  /// Which product a permission key belongs to; null for core keys.
  static String? productFor(String permission) {
    if (permission == '*') return null;
    final module = permission.split('.').first;
    if (_coreModules.contains(module)) return null;
    if (module.startsWith('hr-')) return 'HRMS';
    return 'ERP';
  }

  bool can(String permission) {
    final product = productFor(permission);
    if (product != null && !products.contains(product)) return false;
    return isOwner || permissions.contains(permission);
  }

  bool canAny(Iterable<String> keys) => keys.any(can);
}
