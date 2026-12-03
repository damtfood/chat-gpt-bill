import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/panel.dart';
import '../../auth/data/auth_providers.dart';
import '../../../core/security/permissions.dart';
import '../data/dashboard_providers.dart';
import '../data/dashboard_repository.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    final summary = ref.watch(dashboardProvider);
    return summary.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('${t('unexpected_error')}\n$e'))),
      data: (data) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(26, 25, 26, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1500),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('BUSINESS OVERVIEW', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.emerald, fontWeight: FontWeight.w800, letterSpacing: 1.7)),
                  const SizedBox(height: 7),
                  Text(data.profile.businessName.trim().isEmpty ? t('dashboard') : data.profile.businessName.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                  const SizedBox(height: 5),
                  Text('${t('today')}  •  ${formatLongDate(DateTime.now())}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                ])),
                const SizedBox(width: 12),
                _TodayBadge(),
              ]),
              const SizedBox(height: 22),
              _WelcomeBanner(name: ref.watch(authControllerProvider).user?.fullName ?? ''),
              const SizedBox(height: 22),
              Row(children: [
                Expanded(child: Text('Workspace snapshot', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                Text('Live local data', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.muted)),
              ]),
              const SizedBox(height: 13),
              _Figures(data: data),
              const SizedBox(height: 22),
              Text('Quick actions', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 13),
              _QuickActions(),
              const SizedBox(height: 22),
              LayoutBuilder(builder: (context, box) {
                final activity = _ActivityPanel(data: data);
                final profile = _ProfilePanel(data: data);
                if (box.maxWidth < 900) return Column(children: [activity, const SizedBox(height: 16), profile]);
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: activity), const SizedBox(width: 16), Expanded(flex: 2, child: profile)]);
              }),
              const SizedBox(height: 16),
              const _OfflineStatus(),
            ]),
          ),
        ),
      ),
    );
  }
}

class _TodayBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: AppColors.line)),
    child: const Row(children: [Icon(Icons.wb_sunny_outlined, color: AppColors.gold, size: 17), SizedBox(width: 8), Text('Today', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))]),
  );
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(23, 22, 20, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF0D6558), Color(0xFF0B8870), Color(0xFF116E67)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.emerald.withAlpha(38), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('WELCOME BACK${name.trim().isEmpty ? '' : ', ${name.trim().toUpperCase()}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(185), fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w800)),
          const SizedBox(height: 9),
          const Text('Run your business\nwith confidence.', style: TextStyle(color: Colors.white, fontSize: 22, height: 1.18, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
          const SizedBox(height: 8),
          Text('Your billing, inventory and business activity in one place.', style: TextStyle(color: Colors.white.withAlpha(205), fontSize: 11)),
        ])),
        const SizedBox(width: 12),
        Container(width: 74, height: 74, decoration: BoxDecoration(color: Colors.white.withAlpha(20), borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white.withAlpha(35))), child: const Icon(Icons.store_mall_directory_rounded, color: Colors.white, size: 38)),
      ]),
    );
  }
}

class _Figures extends ConsumerWidget {
  const _Figures({required this.data});
  final DashboardSummary data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    final items = [
      (t('active_users'), data.activeUsers, Icons.groups_2_rounded, const Color(0xFF277D70)),
      (t('logins_today'), data.loginsToday, Icons.login_rounded, const Color(0xFF5277B8)),
      (t('failed_logins_today'), data.failedLoginsToday, Icons.shield_outlined, const Color(0xFFC17A39)),
      (t('activity_today'), data.auditEventsToday, Icons.bolt_rounded, const Color(0xFF8A65B5)),
    ];
    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth >= 1050 ? 4 : box.maxWidth >= 560 ? 2 : 1;
      final gap = 13.0;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final item in items) SizedBox(width: width, child: _MetricCard(label: item.$1, value: item.$2, icon: item.$3, accent: item.$4))]);
    });
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value, required this.icon, required this.accent});
  final String label;
  final int value;
  final IconData icon;
  final Color accent;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: AppColors.line), boxShadow: [BoxShadow(color: const Color(0xFF142D35).withAlpha(5), blurRadius: 15, offset: const Offset(0, 5))]),
    child: Row(children: [
      Container(width: 43, height: 43, decoration: BoxDecoration(color: accent.withAlpha(17), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: accent, size: 21)),
      const SizedBox(width: 13),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w600)), const SizedBox(height: 5), Text('$value', style: const TextStyle(color: AppColors.ink, fontSize: 24, height: 1, fontWeight: FontWeight.w800, letterSpacing: -0.7))])),
    ]),
  );
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final actions = [
      ('New sale', 'Start a checkout', Icons.point_of_sale_rounded, '/workspace/pos'),
      ('Products', 'Manage catalogue', Icons.inventory_2_rounded, '/workspace/products'),
      ('Purchase', 'Receive stock', Icons.shopping_bag_rounded, '/workspace/purchases'),
      ('Reports', 'Review performance', Icons.query_stats_rounded, '/workspace/reports'),
    ];
    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth > 850 ? 4 : box.maxWidth > 520 ? 2 : 1;
      final gap = 12.0;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final action in actions)
          SizedBox(width: width, child: Material(color: Colors.white, borderRadius: BorderRadius.circular(15), child: InkWell(
            borderRadius: BorderRadius.circular(15), onTap: () => context.go(action.$4),
            child: Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: AppColors.line)), child: Row(children: [Container(width: 38, height: 38, decoration: BoxDecoration(color: AppColors.emeraldSoft, borderRadius: BorderRadius.circular(11)), child: Icon(action.$3, color: AppColors.emerald, size: 19)), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(action.$1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)), const SizedBox(height: 3), Text(action.$2, style: const TextStyle(color: AppColors.muted, fontSize: 10))])), const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppColors.muted)])),
          ))),
      ]);
    });
  }
}

class _ActivityPanel extends ConsumerWidget {
  const _ActivityPanel({required this.data});
  final DashboardSummary data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    return Panel(title: t('recent_activity'), child: data.recentActivity.isEmpty
        ? Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Center(child: Text(t('no_activity'), style: const TextStyle(color: AppColors.muted))))
        : Column(children: [for (var i = 0; i < data.recentActivity.length; i++) _ActivityRow(log: data.recentActivity[i], label: _label(t, data.recentActivity[i]), last: i == data.recentActivity.length - 1)]));
  }
  String _label(AppStrings t, AuditLog log) { final key = 'action.${log.action}'; final text = t(key); return text == key ? log.action : text; }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.log, required this.label, required this.last});
  final AuditLog log;
  final String label;
  final bool last;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 11),
    decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: AppColors.line))),
    child: Row(children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: AppColors.emeraldSoft, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.history_rounded, color: AppColors.emerald, size: 17)), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)), if (log.username != null) Text(log.username!, style: const TextStyle(color: AppColors.muted, fontSize: 10))])), Text(formatDateTime(log.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: 10))]),
  );
}

class _ProfilePanel extends ConsumerWidget {
  const _ProfilePanel({required this.data});
  final DashboardSummary data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    final user = ref.watch(authControllerProvider).user;
    final missing = data.missingProfileFields;
    final done = data.profileFieldTotal - missing.length;
    final canEdit = user?.can(Perm.settingsManage) ?? false;
    final progress = data.profileFieldTotal == 0 ? 1.0 : done / data.profileFieldTotal;
    return Panel(title: t('setup_progress'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('$done', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink)), Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(' / ${data.profileFieldTotal} complete', style: const TextStyle(color: AppColors.muted, fontSize: 11)))]),
      const SizedBox(height: 10), ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: AppColors.emeraldSoft)),
      const SizedBox(height: 14),
      if (missing.isEmpty) Row(children: [const Icon(Icons.verified_rounded, color: AppColors.emerald, size: 18), const SizedBox(width: 8), Expanded(child: Text(t('setup_complete'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)))])
      else for (final key in missing) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [const Icon(Icons.circle_outlined, size: 8, color: AppColors.gold), const SizedBox(width: 9), Expanded(child: Text(t(key), style: const TextStyle(fontSize: 11))), if (canEdit) TextButton(onPressed: () => context.go('/settings'), child: Text(t('fill_in')))])),
    ]));
  }
}

class _OfflineStatus extends StatelessWidget {
  const _OfflineStatus();
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11), decoration: BoxDecoration(color: AppColors.emeraldSoft, borderRadius: BorderRadius.circular(12)), child: const Row(children: [Icon(Icons.shield_rounded, color: AppColors.emerald, size: 17), SizedBox(width: 9), Expanded(child: Text('Offline-ready workspace  •  Your business data is stored locally on this device.', style: TextStyle(color: AppColors.emeraldDark, fontSize: 10, fontWeight: FontWeight.w600)))]));
}
