import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/widgets/panel.dart';
import '../../billing/printing/invoice_branding.dart';

/// Settings section: bill logo and footer note.
class BillBrandingPanel extends ConsumerStatefulWidget {
  const BillBrandingPanel({super.key});

  @override
  ConsumerState<BillBrandingPanel> createState() => _BillBrandingPanelState();
}

class _BillBrandingPanelState extends ConsumerState<BillBrandingPanel> {
  final _footer = TextEditingController();
  Uint8List? _logo;
  bool _loaded = false;

  InvoiceBranding get _branding =>
      InvoiceBranding(ref.read(appDatabaseProvider));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _footer.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final logo = await _branding.loadLogo();
      final footer = await _branding.loadFooter();
      if (!mounted) return;
      setState(() {
        _logo = logo;
        _footer.text = footer;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickLogo() async {
    try {
      final result = await FilePicker.platform
          .pickFiles(type: FileType.image, withData: true);
      final bytes = result?.files.single.bytes;
      if (bytes == null) return;
      await _branding.saveLogo(bytes);
      if (!mounted) return;
      setState(() => _logo = bytes);
      _toast('Logo saved. It will appear on printed bills.');
    } catch (e) {
      _toast('Could not save logo: $e');
    }
  }

  Future<void> _removeLogo() async {
    await _branding.removeLogo();
    if (mounted) setState(() => _logo = null);
    _toast('Logo removed.');
  }

  Future<void> _saveFooter() async {
    try {
      await _branding.saveFooter(_footer.text);
      _toast('Bill footer saved.');
    } catch (e) {
      _toast('Could not save footer: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'Bill logo & footer',
      child: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: _logo == null
                          ? const Icon(Icons.image_outlined, size: 40)
                          : Padding(
                              padding: const EdgeInsets.all(6),
                              child: Image.memory(_logo!, fit: BoxFit.contain),
                            ),
                    ),
                    const SizedBox(width: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: _pickLogo,
                          icon: const Icon(Icons.upload_file),
                          label: Text(_logo == null ? 'Add logo' : 'Change logo'),
                        ),
                        if (_logo != null)
                          OutlinedButton.icon(
                            onPressed: _removeLogo,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Remove logo'),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _footer,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Bill footer note (optional)',
                    hintText: 'e.g. Thank you! Visit again.',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saveFooter,
                    child: const Text('Save footer'),
                  ),
                ),
              ],
            ),
    );
  }
}
