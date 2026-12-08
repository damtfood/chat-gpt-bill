import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/panel.dart';
import '../../auth/data/auth_providers.dart';
import '../data/settings_providers.dart';
import 'bill_branding_panel.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return settings.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      // A new key after every save rebuilds the form from the stored values.
      data: (profile) => _SettingsForm(
        key: ValueKey(profile.updatedAt),
        initial: profile,
      ),
    );
  }
}

final RegExp _gstinRule =
    RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');
final RegExp _emailRule = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _prefixRule = RegExp(r'^[A-Za-z0-9-]{1,10}$');

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({super.key, required this.initial});

  final BusinessProfile initial;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  late final TextEditingController _gstin;
  late final TextEditingController _prefix;
  late final TextEditingController _nextNumber;
  late final TextEditingController _decimals;
  late final TextEditingController _gstRate;
  late final TextEditingController _unit;

  late bool _gstEnabled;
  late bool _negativeStock;
  late int _fyStart;
  late String _payment;
  late String _template;
  late int _thermal;
  late String _language;
  late String _theme;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    _name = TextEditingController(text: s.businessName);
    _address = TextEditingController(text: s.address);
    _mobile = TextEditingController(text: s.mobile);
    _email = TextEditingController(text: s.email);
    _gstin = TextEditingController(text: s.gstin);
    _prefix = TextEditingController(text: s.invoicePrefix);
    _nextNumber = TextEditingController(text: '${s.nextInvoiceNumber}');
    _decimals = TextEditingController(text: '${s.decimalPrecision}');
    _gstRate = TextEditingController(text: _trimRate(s.defaultGstRate));
    _unit = TextEditingController(text: s.defaultUnit);
    _gstEnabled = s.gstEnabled;
    _negativeStock = s.negativeStockAllowed;
    _fyStart = s.financialYearStartMonth == 1 ? 1 : 4;
    _payment = s.defaultPaymentMethod;
    _template = s.invoiceTemplate == 'challan' ? 'challan' : 'standard';
    _thermal = s.thermalPrinterWidth == 58 ? 58 : 80;
    _language = s.language;
    _theme = s.themeMode;
  }

  @override
  void dispose() {
    for (final c in [
      _name, _address, _mobile, _email, _gstin, _prefix,
      _nextNumber, _decimals, _gstRate, _unit,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _trimRate(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final actor = ref.read(authControllerProvider).user;
    if (actor == null) return;
    final t = ref.read(stringsProvider);
    final ctx = context;
    setState(() => _saving = true);
    try {
      final next = widget.initial.copyWith(
        businessName: _name.text.trim(),
        address: _address.text.trim(),
        mobile: _mobile.text.trim(),
        email: _email.text.trim(),
        gstin: _gstin.text.trim().toUpperCase(),
        gstEnabled: _gstEnabled,
        defaultGstRate: double.parse(_gstRate.text.trim()),
        financialYearStartMonth: _fyStart,
        invoicePrefix: _prefix.text.trim().toUpperCase(),
        nextInvoiceNumber: int.parse(_nextNumber.text.trim()),
        decimalPrecision: int.parse(_decimals.text.trim()),
        defaultUnit: _unit.text.trim().toUpperCase(),
        defaultPaymentMethod: _payment,
        invoiceTemplate: _template,
        thermalPrinterWidth: _thermal,
        negativeStockAllowed: _negativeStock,
        language: _language,
        themeMode: _theme,
      );
      await ref.read(settingsRepositoryProvider).save(next, actor: actor);
      if (ctx.mounted) showToast(ctx, t('saved'));
    } catch (_) {
      if (ctx.mounted) showToast(ctx, t('save_failed'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String label, {String? helper}) =>
      InputDecoration(
        labelText: label,
        helperText: helper,
        border: const OutlineInputBorder(),
      );

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider);
    String? notEmpty(String? v) =>
        (v == null || v.trim().isEmpty) ? t('required') : null;

    Widget field(Widget child) => SizedBox(width: 320, child: child);

    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('settings'),
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            Panel(
              title: t('business_profile'),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  field(TextFormField(
                    controller: _name,
                    decoration: _decoration(t('business_name')),
                    validator: notEmpty,
                  )),
                  field(TextFormField(
                    controller: _mobile,
                    keyboardType: TextInputType.phone,
                    decoration: _decoration(t('mobile')),
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return null;
                      return RegExp(r'^\d{10}$').hasMatch(value)
                          ? null
                          : t('invalid_mobile');
                    },
                  )),
                  field(TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _decoration(t('email')),
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return null;
                      return _emailRule.hasMatch(value)
                          ? null
                          : t('invalid_email');
                    },
                  )),
                  SizedBox(
                    width: 656,
                    child: TextFormField(
                      controller: _address,
                      minLines: 2,
                      maxLines: 3,
                      decoration: _decoration(t('address')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Panel(
              title: t('tax'),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 656,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t('gst_enabled')),
                      value: _gstEnabled,
                      onChanged: (v) => setState(() => _gstEnabled = v),
                    ),
                  ),
                  field(TextFormField(
                    controller: _gstin,
                    enabled: _gstEnabled,
                    textCapitalization: TextCapitalization.characters,
                    decoration: _decoration(t('gstin')),
                    validator: (v) {
                      final value = (v ?? '').trim().toUpperCase();
                      if (!_gstEnabled || value.isEmpty) return null;
                      return _gstinRule.hasMatch(value)
                          ? null
                          : t('invalid_gstin');
                    },
                  )),
                  field(TextFormField(
                    controller: _gstRate,
                    enabled: _gstEnabled,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: _decoration(t('default_gst_rate')),
                    validator: (v) {
                      final rate = double.tryParse((v ?? '').trim());
                      return (rate == null || rate < 0 || rate > 28)
                          ? t('invalid_rate')
                          : null;
                    },
                  )),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Panel(
              title: t('invoicing'),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  field(TextFormField(
                    controller: _prefix,
                    textCapitalization: TextCapitalization.characters,
                    decoration: _decoration(t('invoice_prefix')),
                    validator: (v) => _prefixRule.hasMatch((v ?? '').trim())
                        ? null
                        : t('invalid_prefix'),
                  )),
                  field(TextFormField(
                    controller: _nextNumber,
                    keyboardType: TextInputType.number,
                    decoration: _decoration(t('next_invoice_number')),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      return (n == null || n < 1) ? t('invalid_number') : null;
                    },
                  )),
                  field(TextFormField(
                    controller: _decimals,
                    keyboardType: TextInputType.number,
                    decoration: _decoration(t('decimal_places')),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      return (n == null || n < 0 || n > 4)
                          ? t('invalid_decimals')
                          : null;
                    },
                  )),
                  field(InputDecorator(
                    decoration: _decoration(t('currency')),
                    child: Text('${widget.initial.currencyCode} '
                        '(${widget.initial.currencySymbol})'),
                  )),
                  _labeled(
                    t('financial_year'),
                    SegmentedButton<int>(
                      segments: [
                        ButtonSegment(value: 4, label: Text(t('fy_apr'))),
                        ButtonSegment(value: 1, label: Text(t('fy_jan'))),
                      ],
                      selected: {_fyStart},
                      onSelectionChanged: (s) =>
                          setState(() => _fyStart = s.first),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Panel(
              title: t('defaults'),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  field(TextFormField(
                    controller: _unit,
                    textCapitalization: TextCapitalization.characters,
                    decoration: _decoration(t('default_unit')),
                    validator: notEmpty,
                  )),
                  _labeled(
                    t('default_payment'),
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(value: 'CASH', label: Text(t('pay_cash'))),
                        ButtonSegment(value: 'UPI', label: Text(t('pay_upi'))),
                        ButtonSegment(value: 'CARD', label: Text(t('pay_card'))),
                        ButtonSegment(
                          value: 'CREDIT',
                          label: Text(t('pay_credit')),
                        ),
                      ],
                      selected: {_payment},
                      onSelectionChanged: (s) =>
                          setState(() => _payment = s.first),
                    ),
                  ),
                  SizedBox(
                    width: 656,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t('negative_stock')),
                      value: _negativeStock,
                      onChanged: (v) => setState(() => _negativeStock = v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Panel(
              title: t('printing'),
              child: Wrap(
                spacing: 24,
                runSpacing: 16,
                children: [
                  _labeled(
                    t('thermal_width'),
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 58, label: Text('58 mm')),
                        ButtonSegment(value: 80, label: Text('80 mm')),
                      ],
                      selected: {_thermal},
                      onSelectionChanged: (s) =>
                          setState(() => _thermal = s.first),
                    ),
                  ),
                  _labeled(
                    t('invoice_template'),
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'standard',
                          label: Text(t('tpl_standard')),
                        ),
                        ButtonSegment(
                          value: 'challan',
                          label: Text(t('tpl_challan')),
                        ),
                      ],
                      selected: {_template},
                      onSelectionChanged: (s) =>
                          setState(() => _template = s.first),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const BillBrandingPanel(),
            const SizedBox(height: 20),
            Panel(
              title: t('preferences'),
              child: Wrap(
                spacing: 24,
                runSpacing: 16,
                children: [
                  _labeled(
                    t('language'),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'en', label: Text('English')),
                        ButtonSegment(value: 'ta', label: Text('தமிழ்')),
                      ],
                      selected: {_language},
                      onSelectionChanged: (s) =>
                          setState(() => _language = s.first),
                    ),
                  ),
                  _labeled(
                    t('theme'),
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'system',
                          label: Text(t('theme_system')),
                        ),
                        ButtonSegment(
                          value: 'light',
                          label: Text(t('theme_light')),
                        ),
                        ButtonSegment(
                          value: 'dark',
                          label: Text(t('theme_dark')),
                        ),
                      ],
                      selected: {_theme},
                      onSelectionChanged: (s) =>
                          setState(() => _theme = s.first),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(t('save_changes')),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _labeled(String label, Widget child) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 6),
          child,
        ],
      );
}
