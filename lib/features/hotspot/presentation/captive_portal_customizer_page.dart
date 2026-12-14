import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/entities/captive_portal_template.dart';
import '../domain/services/captive_portal_service.dart';

class CaptivePortalCustomizerPage extends StatefulWidget {
  const CaptivePortalCustomizerPage({super.key});

  @override
  State<CaptivePortalCustomizerPage> createState() =>
      _CaptivePortalCustomizerPageState();
}

class _CaptivePortalCustomizerPageState
    extends State<CaptivePortalCustomizerPage> {
  late CaptivePortalTemplate _template;
  final CaptivePortalService _portalService = const CaptivePortalService();
  CaptivePortalVendor _selectedVendor = CaptivePortalVendor.mikrotik;

  late TextEditingController _businessNameCtrl;
  late TextEditingController _headlineCtrl;
  late TextEditingController _taglineCtrl;
  late TextEditingController _buttonLabelCtrl;
  late TextEditingController _supportContactCtrl;

  @override
  void initState() {
    super.initState();
    _template = CaptivePortalTemplate.defaultTemplate();
    _businessNameCtrl = TextEditingController(text: _template.businessName);
    _headlineCtrl = TextEditingController(text: _template.welcomeHeadline);
    _taglineCtrl = TextEditingController(text: _template.tagline);
    _buttonLabelCtrl = TextEditingController(text: _template.loginButtonLabel);
    _supportContactCtrl = TextEditingController(text: _template.supportContact);
  }

  @override
  void dispose() {
    _businessNameCtrl.dispose();
    _headlineCtrl.dispose();
    _taglineCtrl.dispose();
    _buttonLabelCtrl.dispose();
    _supportContactCtrl.dispose();
    super.dispose();
  }

  void _exportHtml() {
    final html = _portalService.generateHtml(
      _template,
      vendor: _selectedVendor,
    );
    Clipboard.setData(ClipboardData(text: html));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported HTML for ${_selectedVendor.name.toUpperCase()} copied to clipboard!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Captive Portal Customizer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Copy HTML',
            onPressed: _exportHtml,
          ),
        ],
      ),
      body: Row(
        children: [
          Expanded(
            flex: 5,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Target Router Platform',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<CaptivePortalVendor>(
                    segments: const [
                      ButtonSegment(
                        value: CaptivePortalVendor.mikrotik,
                        label: Text('MikroTik'),
                      ),
                      ButtonSegment(
                        value: CaptivePortalVendor.openwrt,
                        label: Text('OpenWrt'),
                      ),
                      ButtonSegment(
                        value: CaptivePortalVendor.ruijie,
                        label: Text('Ruijie'),
                      ),
                    ],
                    selected: {_selectedVendor},
                    onSelectionChanged: (set) {
                      setState(() => _selectedVendor = set.first);
                    },
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _businessNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Business / Hotspot Name',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => setState(
                      () => _template = _template.copyWith(businessName: val),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _headlineCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Welcome Headline',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => setState(
                      () =>
                          _template = _template.copyWith(welcomeHeadline: val),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _taglineCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tagline & Instructions',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => setState(
                      () => _template = _template.copyWith(tagline: val),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _buttonLabelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Button Label',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => setState(
                      () =>
                          _template = _template.copyWith(loginButtonLabel: val),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _supportContactCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Support Contact Info',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => setState(
                      () => _template = _template.copyWith(supportContact: val),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _exportHtml,
                    icon: const Icon(Icons.download),
                    label: const Text('Export Portal HTML Package'),
                  ),
                ],
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            flex: 4,
            child: _CaptivePortalPreview(
              template: _template,
              vendor: _selectedVendor,
            ),
          ),
        ],
      ),
    );
  }
}

class _CaptivePortalPreview extends StatelessWidget {
  const _CaptivePortalPreview({required this.template, required this.vendor});

  final CaptivePortalTemplate template;
  final CaptivePortalVendor vendor;

  Color _color(String value, Color fallback) {
    final normalized = value.replaceFirst('#', '').trim();
    final hex = normalized.length == 6 ? 'FF$normalized' : normalized;
    final parsed = int.tryParse(hex, radix: 16);
    return parsed == null ? fallback : Color(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = _color(
      template.backgroundColorHex,
      theme.colorScheme.surface,
    );
    final card = _color(
      template.cardColorHex,
      theme.colorScheme.surfaceContainerHighest,
    );
    final primary = _color(template.primaryColorHex, theme.colorScheme.primary);
    final text = _color(template.textColorHex, theme.colorScheme.onSurface);
    return Container(
      color: theme.colorScheme.surfaceContainerLowest,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.visibility_outlined),
              const SizedBox(width: 8),
              Text('Live portal preview', style: theme.textTheme.titleMedium),
              const Spacer(),
              Chip(label: Text(vendor.name.toUpperCase())),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 0.62,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: Card(
                        color: card,
                        elevation: 8,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: primary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  template.businessName,
                                  style: TextStyle(
                                    color: primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                template.welcomeHeadline,
                                style: TextStyle(
                                  color: text,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                template.tagline,
                                style: TextStyle(
                                  color: text.withValues(alpha: 0.75),
                                  fontSize: 12,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 18),
                              if (template.showVoucherInput)
                                TextField(
                                  enabled: false,
                                  decoration: InputDecoration(
                                    labelText: 'Voucher code',
                                    labelStyle: TextStyle(
                                      color: text.withValues(alpha: 0.75),
                                    ),
                                    prefixIcon: Icon(
                                      Icons.confirmation_number_outlined,
                                      color: primary,
                                    ),
                                    filled: true,
                                    fillColor: Colors.black.withValues(
                                      alpha: 0.16,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              if (template.showMemberInput) ...[
                                const SizedBox(height: 10),
                                TextField(
                                  enabled: false,
                                  decoration: InputDecoration(
                                    labelText: 'Username / member login',
                                    labelStyle: TextStyle(
                                      color: text.withValues(alpha: 0.75),
                                    ),
                                    prefixIcon: Icon(
                                      Icons.person_outline,
                                      color: primary,
                                    ),
                                    filled: true,
                                    fillColor: Colors.black.withValues(
                                      alpha: 0.16,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: null,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primary,
                                  ),
                                  child: Text(template.loginButtonLabel),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                '${template.termsAndConditions}\n\n${template.supportContact}',
                                style: TextStyle(
                                  color: text.withValues(alpha: 0.65),
                                  fontSize: 10,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
