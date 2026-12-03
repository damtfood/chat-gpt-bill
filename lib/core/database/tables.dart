import 'package:drift/drift.dart';

class Roles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 2, max: 40).unique()();
  TextColumn get description => text().nullable()();
  BoolColumn get isSystem => boolean().withDefault(const Constant(true))();
}

class Permissions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().withLength(min: 3, max: 80).unique()();
  TextColumn get label => text()();
  TextColumn get module => text()();
}

class RolePermissions extends Table {
  IntColumn get roleId =>
      integer().references(Roles, #id, onDelete: KeyAction.cascade)();
  IntColumn get permissionId =>
      integer().references(Permissions, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {roleId, permissionId};
}

class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get username => text().withLength(min: 3, max: 40).unique()();
  TextColumn get fullName => text().withLength(min: 1, max: 80)();
  TextColumn get passwordHash => text()();
  IntColumn get roleId => integer().references(Roles, #id)();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get mustChangePassword =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now())();
  DateTimeColumn get lastLoginAt => dateTime().nullable()();
}

/// Single-row table (id is always 1) holding the business configuration.
@DataClassName('BusinessProfile')
class BusinessSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get businessName => text().withDefault(const Constant(''))();
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get mobile => text().withDefault(const Constant(''))();
  TextColumn get email => text().withDefault(const Constant(''))();
  TextColumn get gstin => text().withDefault(const Constant(''))();
  BoolColumn get gstEnabled => boolean().withDefault(const Constant(true))();
  RealColumn get defaultGstRate => real().withDefault(const Constant(18))();
  IntColumn get financialYearStartMonth =>
      integer().withDefault(const Constant(4))();
  TextColumn get invoicePrefix =>
      text().withDefault(const Constant('INV'))();
  IntColumn get nextInvoiceNumber =>
      integer().withDefault(const Constant(1))();
  TextColumn get currencyCode => text().withDefault(const Constant('INR'))();
  TextColumn get currencySymbol => text().withDefault(const Constant('₹'))();
  IntColumn get decimalPrecision => integer().withDefault(const Constant(2))();
  TextColumn get defaultUnit => text().withDefault(const Constant('PCS'))();
  TextColumn get defaultPaymentMethod =>
      text().withDefault(const Constant('CASH'))();
  TextColumn get invoiceTemplate =>
      text().withDefault(const Constant('standard'))();
  IntColumn get thermalPrinterWidth =>
      integer().withDefault(const Constant(80))();
  BoolColumn get negativeStockAllowed =>
      boolean().withDefault(const Constant(false))();
  TextColumn get language => text().withDefault(const Constant('en'))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now())();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_audit_logs_created_at', columns: {#createdAt})
class AuditLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId => integer().nullable().references(Users, #id)();
  TextColumn get username => text().nullable()();
  TextColumn get action => text()();
  TextColumn get entity => text().nullable()();
  TextColumn get entityId => text().nullable()();
  TextColumn get details => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now())();
}

@TableIndex(
  name: 'idx_login_attempts_user_time',
  columns: {#username, #attemptedAt},
)
class LoginAttempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get username => text()();
  BoolColumn get success => boolean()();
  IntColumn get userId => integer().nullable().references(Users, #id)();
  DateTimeColumn get attemptedAt =>
      dateTime().clientDefault(() => DateTime.now())();
}
