import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/data/settings_providers.dart';

/// Shared frame for the sign-in and first-run setup screens.
class AuthScaffold extends ConsumerWidget {
  const AuthScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    final name = ref.watch(
      settingsProvider.select((s) => s.valueOrNull?.businessName ?? ''),
    );
    final title = name.trim().isEmpty ? t('app_name') : name.trim();
    final wide = MediaQuery.sizeOf(context).width >= 860;

    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: child,
        ),
      ),
    );

    if (!wide) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.peacockDeep, AppColors.emeraldDark], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                child: Row(children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.white.withAlpha(22), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.storefront_rounded, color: Colors.white)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800))),
                ]),
              ),
              Expanded(child: form),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.peacockDeep, AppColors.emeraldDark, Color(0xFF0A7966)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
              padding: const EdgeInsets.all(56),
              alignment: Alignment.bottomLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(width: 4, height: 120, decoration: BoxDecoration(color: AppColors.saffron, borderRadius: BorderRadius.circular(8))),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          t('tagline'),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(flex: 4, child: form),
        ],
      ),
    );
  }
}
