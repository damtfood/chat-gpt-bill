import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/data/auth_providers.dart';
import '../../features/auth/domain/app_user.dart';
import '../../features/settings/data/settings_providers.dart';
import '../l10n/app_strings.dart';
import '../security/permissions.dart';
import '../theme/app_theme.dart';
import '../widgets/feedback.dart';

class NavItem {
  const NavItem(this.route, this.icon, this.labelKey, this.permission);
  final String route;
  final IconData icon;
  final String labelKey;
  final String permission;
}

const List<NavItem> kNavItems = [
  NavItem('/dashboard', Icons.grid_view_rounded, 'dashboard', Perm.dashboardView),
  NavItem('/workspace/pos', Icons.point_of_sale_rounded, 'POS Billing', Perm.salesCreate),
  NavItem('/workspace/sales', Icons.receipt_long_rounded, 'Sales History', Perm.salesCreate),
  NavItem('/workspace/collections', Icons.payments_rounded, 'Due Collections', Perm.accountsView),
  NavItem('/workspace/returns', Icons.assignment_return_rounded, 'Sales Returns', Perm.salesRefund),
  NavItem('/workspace/products', Icons.inventory_2_rounded, 'Products & Barcode', Perm.productsManage),
  NavItem('/workspace/inventory', Icons.warehouse_rounded, 'Inventory', Perm.inventoryManage),
  NavItem('/workspace/customers', Icons.groups_rounded, 'Customers', Perm.customersManage),
  NavItem('/workspace/suppliers', Icons.local_shipping_rounded, 'Suppliers', Perm.suppliersManage),
  NavItem('/workspace/purchases', Icons.shopping_bag_rounded, 'Purchases', Perm.purchasesManage),
  NavItem('/workspace/purchase-returns', Icons.assignment_return_outlined, 'Purchase Returns', Perm.purchasesManage),
  NavItem('/workspace/supplier-payments', Icons.account_balance_wallet_rounded, 'Supplier Payments', Perm.accountsView),
  NavItem('/workspace/expenses', Icons.receipt_long_outlined, 'Expenses', Perm.accountsView),
  NavItem('/workspace/accounts', Icons.account_balance_rounded, 'Accounts', Perm.accountsView),
  NavItem('/workspace/reports', Icons.query_stats_rounded, 'Reports', Perm.reportsView),
  NavItem('/workspace/staff', Icons.badge_rounded, 'Staff', Perm.usersManage),
  NavItem('/workspace/backup', Icons.cloud_done_rounded, 'Backup', Perm.backupManage),
  NavItem('/settings', Icons.settings_rounded, 'settings', Perm.settingsManage),
];

const List<LogicalKeyboardKey> _digitKeys = [
  LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5, LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7, LogicalKeyboardKey.digit8, LogicalKeyboardKey.digit9,
];

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return const SizedBox.shrink();
    final t = ref.watch(stringsProvider);
    final items = [for (final item in kNavItems) if (user.can(item.permission)) item];
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final current = items.where((item) => location.startsWith(item.route));
    final title = current.isEmpty ? t('app_name') : t(current.first.labelKey);
    final shortcuts = <ShortcutActivator, VoidCallback>{
      for (var i = 0; i < items.length && i < _digitKeys.length; i++)
        SingleActivator(_digitKeys[i], control: true): () => context.go(items[i].route),
    };
    Widget sidebar({required bool closeOnTap}) => _PremiumSidebar(user: user, items: items, location: location, closeOnTap: closeOnTap);

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        autofocus: true,
        child: wide
            ? Scaffold(body: Row(children: [SizedBox(width: 264, child: sidebar(closeOnTap: false)), Expanded(child: child)]))
            : Scaffold(
                appBar: AppBar(title: Text(title), leading: Builder(builder: (ctx) => IconButton(icon: const Icon(Icons.menu_rounded), onPressed: () => Scaffold.of(ctx).openDrawer()))),
                drawer: Drawer(width: 286, backgroundColor: AppColors.emeraldDark, child: sidebar(closeOnTap: true)),
                body: child,
              ),
      ),
    );
  }
}

class _PremiumSidebar extends ConsumerWidget {
  const _PremiumSidebar({required this.user, required this.items, required this.location, required this.closeOnTap});
  final AppUser user;
  final List<NavItem> items;
  final String location;
  final bool closeOnTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    final businessName = ref.watch(settingsProvider.select((s) => s.valueOrNull?.businessName ?? ''));
    final title = businessName.trim().isEmpty ? t('app_name') : businessName.trim();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groups = <String, List<NavItem>>{
      'OVERVIEW': items.where((e) => e.route == '/dashboard').toList(),
      'SALES & CHECKOUT': items.where((e) => ['/workspace/pos','/workspace/sales','/workspace/collections','/workspace/returns'].contains(e.route)).toList(),
      'CATALOGUE & STOCK': items.where((e) => ['/workspace/products','/workspace/inventory'].contains(e.route)).toList(),
      'BUSINESS PARTNERS': items.where((e) => ['/workspace/customers','/workspace/suppliers'].contains(e.route)).toList(),
      'PURCHASES & FINANCE': items.where((e) => ['/workspace/purchases','/workspace/purchase-returns','/workspace/supplier-payments','/workspace/expenses','/workspace/accounts'].contains(e.route)).toList(),
      'INSIGHTS & CONTROL': items.where((e) => ['/workspace/reports','/workspace/staff','/workspace/backup','/settings'].contains(e.route)).toList(),
    };
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF132329) : const Color(0xFF102D31),
        border: Border(right: BorderSide(color: Colors.white.withAlpha(12))),
      ),
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 18, 20),
            child: Row(children: [
              Container(width: 42, height: 42, decoration: BoxDecoration(color: AppColors.emerald, borderRadius: BorderRadius.circular(13), boxShadow: [BoxShadow(color: AppColors.emerald.withAlpha(70), blurRadius: 18, offset: const Offset(0, 6))]), child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 23)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('UNIVERSAL', style: TextStyle(color: Colors.white.withAlpha(150), fontSize: 9, letterSpacing: 2.2, fontWeight: FontWeight.w800)), const SizedBox(height: 3), Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800))])),
            ]),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Container(height: 1, color: Colors.white.withAlpha(18))),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 16, 12, 12), children: [
            for (final entry in groups.entries)
              if (entry.value.isNotEmpty) ...[
                Padding(padding: const EdgeInsets.fromLTRB(12, 13, 8, 7), child: Text(entry.key, style: TextStyle(color: Colors.white.withAlpha(105), fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.35))),
                for (final item in entry.value)
                  _PremiumNavTile(item: item, label: t(item.labelKey), selected: location.startsWith(item.route), onTap: () { if (closeOnTap) Navigator.of(context).pop(); context.go(item.route); }),
              ],
          ])),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(color: Colors.white.withAlpha(12), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white.withAlpha(18))),
              child: Row(children: [
                CircleAvatar(radius: 17, backgroundColor: const Color(0xFFDBEFE9), child: Text(user.fullName.isEmpty ? 'U' : (user.fullName.trim().isEmpty ? 'U' : user.fullName.trim().substring(0, 1).toUpperCase()), style: const TextStyle(color: AppColors.emeraldDark, fontWeight: FontWeight.w800))),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(user.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)), Text(user.roleName, style: TextStyle(color: Colors.white.withAlpha(145), fontSize: 10))])),
                IconButton(visualDensity: VisualDensity.compact, tooltip: t('logout'), icon: Icon(Icons.logout_rounded, color: Colors.white.withAlpha(180), size: 18), onPressed: () async { final ok = await confirmDialog(context, title: t('logout_confirm'), confirmLabel: t('logout'), cancelLabel: t('cancel')); if (ok) await ref.read(authControllerProvider.notifier).logout(); }),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PremiumNavTile extends StatelessWidget {
  const _PremiumNavTile({required this.item, required this.label, required this.selected, required this.onTap});
  final NavItem item;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? const Color(0xFF087F68) : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            height: 43,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: selected ? BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(color: Colors.white.withAlpha(22)), boxShadow: [BoxShadow(color: AppColors.emerald.withAlpha(35), blurRadius: 12, offset: const Offset(0, 4))]) : null,
            child: Row(children: [Icon(item.icon, size: 18, color: selected ? Colors.white : Colors.white.withAlpha(170)), const SizedBox(width: 12), Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: selected ? Colors.white : Colors.white.withAlpha(205), fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500))), if (selected) Container(width: 5, height: 5, decoration: const BoxDecoration(color: Color(0xFFE4C27B), shape: BoxShape.circle))]),
          ),
        ),
      ),
    );
  }
}
