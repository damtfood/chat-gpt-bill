import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../data/auth_providers.dart';
import '../data/auth_repository.dart';
import 'auth_scaffold.dart';

class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  final _form = GlobalKey<FormState>();
  final _business = TextEditingController();
  final _fullName = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _business.dispose();
    _fullName.dispose();
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final t = ref.read(stringsProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).setup(
            businessName: _business.text,
            fullName: _fullName.text,
            username: _username.text,
            password: _password.text,
          );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = t(authFailureKey(e.failure)));
    } catch (_) {
      if (mounted) setState(() => _error = t('unexpected_error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider);
    String? notEmpty(String? v) =>
        (v == null || v.trim().isEmpty) ? t('required') : null;

    return AuthScaffold(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('setup_title'),
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(t('setup_hint')),
            const SizedBox(height: 24),
            TextFormField(
              controller: _business,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: t('business_name'),
                border: const OutlineInputBorder(),
              ),
              validator: notEmpty,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _fullName,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: t('full_name'),
                border: const OutlineInputBorder(),
              ),
              validator: notEmpty,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _username,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: t('username'),
                helperText: t('username_rule'),
                helperMaxLines: 2,
                border: const OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return t('required');
                return AuthRepository.isValidUsername(v)
                    ? null
                    : t('username_rule');
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: true,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: t('password'),
                border: const OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.length < 6)
                  ? t('password_min')
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirm,
              obscureText: true,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: t('confirm_password'),
                border: const OutlineInputBorder(),
              ),
              validator: (v) =>
                  v != _password.text ? t('password_mismatch') : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: _busy
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(t('create_account')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
