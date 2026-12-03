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
  NavItem('/dashboard', Icons.space_dashboard_outlined, 'dashboard',
      Perm.dashboardView),
  NavItem('/settings', Icons.tune, 'settings', Perm.settingsManage),
];

const List<LogicalKeyboardKey> _digitKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];

/// Sidebar on desktop, drawer on phones. Ctrl+1..9 jumps between sections.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return const SizedBox.shrink();
    final t = ref.watch(stringsProvider);
    final items = [for (final i in kNavItems) if (user.can(i.permission)) i];
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final shortcuts = <ShortcutActivator, VoidCallback>{
      for (var i = 0; i < items.length && i < _digitKeys.length; i++)
        SingleActivator(_digitKeys[i], control: true): () =>
            context.go(items[i].route),
    };

    final current = items.where((i) => location.startsWith(i.route));
    final title = current.isEmpty ? t('app_name') : t(current.first.labelKey);

    Widget sidebar({required bool closeOnTap}) => _Sidebar(
          user: user,
          items: items,
          location: location,
          closeOnTap: closeOnTap,
        );

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        autofocus: true,
        child: wide
            ? Scaffold(
                body: Row(
                  children: [
                    SizedBox(width: 248, child: sidebar(closeOnTap: false)),
                    Expanded(child: child),
                  ],
                ),
              )
            : Scaffold(
                appBar: AppBar(title: Text(title)),
                drawer: Drawer(
                  backgroundColor: AppColors.peacockDeep,
                  child: sidebar(closeOnTap: true),
                ),
                body: child,
              ),
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({
    required this.user,
    required this.items,
    required this.location,
    required this.closeOnTap,
  });

  final AppUser user;
  final List<NavItem> items;
  final String location;
  final bool closeOnTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    final name = ref.watch(
      settingsProvider.select((s) => s.valueOrNull?.businessName ?? ''),
    );
    final title = name.trim().isEmpty ? t('app_name') : name.trim();

    return Container(
      color: AppColors.peacockDeep,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            for (final item in items)
              _NavTile(
                item: item,
                label: t(item.labelKey),
                selected: location.startsWith(item.route),
                onTap: () {
                  if (closeOnTap) Navigator.of(context).pop();
                  context.go(item.route);
                },
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          user.roleName,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: t('logout'),
                    icon: const Icon(Icons.logout, color: Colors.white70),
                    onPressed: () async {
                      final ok = await confirmDialog(
                        context,
                        title: t('logout_confirm'),
                        confirmLabel: t('logout'),
                        cancelLabel: t('cancel'),
                      );
                      if (ok) {
                        await ref
                            .read(authControllerProvider.notifier)
                            .logout();
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final NavItem item;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: selected ? AppColors.peacock : null,
          border: Border(
            left: BorderSide(
              color: selected ? AppColors.saffron : Colors.transparent,
              width: 4,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Icon(item.icon, color: Colors.white, size: 20),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
