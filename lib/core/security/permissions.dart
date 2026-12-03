/// Permission codes used across the application.
class Perm {
  const Perm._();

  static const dashboardView = 'dashboard.view';
  static const settingsManage = 'settings.manage';
  static const usersManage = 'users.manage';
  static const productsManage = 'products.manage';
  static const inventoryManage = 'inventory.manage';
  static const customersManage = 'customers.manage';
  static const suppliersManage = 'suppliers.manage';
  static const salesCreate = 'sales.create';
  static const salesDiscount = 'sales.discount';
  static const salesCancel = 'sales.cancel';
  static const salesRefund = 'sales.refund';
  static const purchasesManage = 'purchases.manage';
  static const accountsView = 'accounts.view';
  static const reportsView = 'reports.view';
  static const backupManage = 'backup.manage';
  static const auditView = 'audit.view';
}

class PermissionDef {
  const PermissionDef(this.code, this.label, this.module);
  final String code;
  final String label;
  final String module;
}

const List<PermissionDef> kPermissionCatalog = [
  PermissionDef(Perm.dashboardView, 'View dashboard', 'Dashboard'),
  PermissionDef(Perm.settingsManage, 'Manage business settings', 'Settings'),
  PermissionDef(Perm.usersManage, 'Manage users and roles', 'Users'),
  PermissionDef(Perm.productsManage, 'Manage products', 'Products'),
  PermissionDef(Perm.inventoryManage, 'Manage inventory', 'Inventory'),
  PermissionDef(Perm.customersManage, 'Manage customers', 'Customers'),
  PermissionDef(Perm.suppliersManage, 'Manage suppliers', 'Suppliers'),
  PermissionDef(Perm.salesCreate, 'Create sales', 'Sales'),
  PermissionDef(Perm.salesDiscount, 'Give discounts', 'Sales'),
  PermissionDef(Perm.salesCancel, 'Cancel bills', 'Sales'),
  PermissionDef(Perm.salesRefund, 'Issue refunds', 'Sales'),
  PermissionDef(Perm.purchasesManage, 'Manage purchases', 'Purchases'),
  PermissionDef(Perm.accountsView, 'View accounts', 'Accounts'),
  PermissionDef(Perm.reportsView, 'View reports', 'Reports'),
  PermissionDef(Perm.backupManage, 'Backup and restore', 'Backup'),
  PermissionDef(Perm.auditView, 'View audit log', 'Audit'),
];

const String kRoleAdmin = 'Admin';
const String kRoleManager = 'Manager';
const String kRoleCashier = 'Cashier';
const String kRoleStaff = 'Staff';

class SystemRoleDef {
  const SystemRoleDef(this.name, this.description, this.permissions);
  final String name;
  final String description;
  final List<String> permissions;
}

final List<SystemRoleDef> kSystemRoles = [
  SystemRoleDef(
    kRoleAdmin,
    'Full access to every module',
    [for (final p in kPermissionCatalog) p.code],
  ),
  SystemRoleDef(
    kRoleManager,
    'Runs the shop; no user management',
    [
      for (final p in kPermissionCatalog)
        if (p.code != Perm.usersManage) p.code,
    ],
  ),
  const SystemRoleDef(
    kRoleCashier,
    'Billing counter',
    [Perm.dashboardView, Perm.salesCreate, Perm.customersManage],
  ),
  const SystemRoleDef(
    kRoleStaff,
    'Stock and product handling',
    [Perm.dashboardView, Perm.productsManage, Perm.inventoryManage],
  ),
];
