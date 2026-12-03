import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/app_strings.dart';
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
      error: (e, _) => Center(child: Text('${t('unexpected_error')}\n$e')),
      data: (data) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              data.profile.businessName.trim().isEmpty
                  ? t('dashboard')
                  : data.profile.businessName.trim(),
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text('${t('today')}: ${formatLongDate(DateTime.now())}'),
            const SizedBox(height: 20),
            _Figures(data: data),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, box) {
                final activity = _ActivityPanel(data: data);
                final progress = _ProfilePanel(data: data);
                if (box.maxWidth < 900) {
                  return Column(
                    children: [progress, const SizedBox(height: 20), activity],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: activity),
                    const SizedBox(width: 20),
                    Expanded(flex: 2, child: progress),
                  ],
                );
              },
            ),
          ],
        ),
      ),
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
      (t('active_users'), data.activeUsers),
      (t('logins_today'), data.loginsToday),
      (t('failed_logins_today'), data.failedLoginsToday),
      (t('activity_today'), data.auditEventsToday),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 900 ? 4 : 2;
        const gap = 16.0;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: _Figure(label: item.$1, value: item.$2),
              ),
          ],
        );
      },
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          left: BorderSide(color: scheme.secondary, width: 3),
          top: BorderSide(color: scheme.outlineVariant),
          right: BorderSide(color: scheme.outlineVariant),
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 6),
          Text(
            '$value',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ActivityPanel extends ConsumerWidget {
  const _ActivityPanel({required this.data});

  final DashboardSummary data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    return Panel(
      title: t('recent_activity'),
      child: data.recentActivity.isEmpty
          ? Text(t('no_activity'))
          : Column(
              children: [
                for (final log in data.recentActivity)
                  _ActivityRow(log: log, label: _label(t, log)),
              ],
            ),
    );
  }

  String _label(AppStrings t, AuditLog log) {
    final key = 'action.${log.action}';
    final text = t(key);
    return text == key ? log.action : text;
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.log, required this.label});

  final AuditLog log;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                if (log.username != null)
                  Text(
                    log.username!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface.withAlpha(150),
                        ),
                  ),
              ],
            ),
          ),
          Text(
            formatDateTime(log.createdAt),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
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

    return Panel(
      title: t('setup_progress'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$done / ${data.profileFieldTotal}'),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: done / data.profileFieldTotal,
            minHeight: 6,
          ),
          const SizedBox(height: 14),
          if (missing.isEmpty)
            Text(t('setup_complete'))
          else
            for (final key in missing)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(t(key))),
                    if (canEdit)
                      TextButton(
                        onPressed: () => context.go('/settings'),
                        child: Text(t('fill_in')),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
