import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/android_extension_bridge.dart';

class ExtensionManagerTab extends ConsumerStatefulWidget {
  const ExtensionManagerTab({super.key});

  @override
  ConsumerState<ExtensionManagerTab> createState() =>
      _ExtensionManagerTabState();
}

class _ExtensionManagerTabState extends ConsumerState<ExtensionManagerTab> {
  final _bridge = AndroidExtensionBridge();
  Map<String, Object?>? _inspection;
  List<String> _trustedSigners = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTrustedSigners();
  }

  Future<void> _loadTrustedSigners() async {
    try {
      final signers = await _bridge.trustedSigners();
      if (mounted) setState(() => _trustedSigners = signers);
    } on MissingPluginException {
      // Non-Android builds intentionally have no APK extension bridge.
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.message ?? error.code);
    }
  }

  Future<void> _inspectApk() async {
    setState(() {
      _loading = true;
      _error = null;
      _inspection = null;
    });
    try {
      final result = await _bridge.inspectApk();
      if (!mounted) return;
      setState(() => _inspection = result);
      await _loadTrustedSigners();
    } on MissingPluginException {
      if (mounted) {
        setState(
          () =>
              _error = 'APK extension inspection is available on Android only.',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? 'Could not inspect this APK.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _trustSigner(String fingerprint) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Trust this signer?'),
        content: Text(
          'Trust APKs signed by this certificate fingerprint?\n\n'
          '$fingerprint\n\n'
          'This only records your trust decision. It does not prove the code is safe, '
          'and this prototype will not install or execute the APK.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Trust signer'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    try {
      await _bridge.trustSigner(fingerprint);
      await _loadTrustedSigners();
      if (mounted) {
        setState(() {
          final current = _inspection;
          if (current != null) {
            final fingerprints =
                (current['signerFingerprints'] as List<Object?>? ?? const [])
                    .whereType<String>();
            current['signerTrusted'] = fingerprints.every(
              _trustedSigners.contains,
            );
            current['status'] = current['signerTrusted'] == true
                ? 'trusted_not_loaded'
                : current['status'];
          }
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? 'Could not trust signer.');
      }
    }
  }

  Future<void> _revokeSigner(String fingerprint) async {
    try {
      await _bridge.revokeSigner(fingerprint);
      await _loadTrustedSigners();
      if (mounted) {
        setState(() {
          final current = _inspection;
          if (current != null) {
            current['signerTrusted'] = false;
            current['status'] = 'requires_trust';
          }
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? 'Could not revoke signer.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inspection = _inspection;
    final compatible = inspection?['compatible'] == true;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Android extensions'),
          subtitle: const Text(
            'Inspect a source APK and review its signing identity. '
            'Runtime loading is intentionally disabled in this milestone.',
          ),
          trailing: IconButton(
            tooltip: 'Inspect APK',
            onPressed: _loading ? null : _inspectApk,
            icon: const Icon(Icons.add),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.security_outlined),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Security boundary',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'A matching signature authenticates the publisher, not the safety '
                  'of its code. APK inspection and signer trust do not sandbox an '
                  'extension. ComicShelf does not install or execute inspected APKs.',
                ),
              ],
            ),
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null)
          ListTile(
            leading: const Icon(Icons.error_outline),
            title: Text(_error!),
          ),
        if (inspection != null) ...[
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text((inspection['name'] as String?) ?? 'Unknown extension'),
            subtitle: Text(
              (inspection['packageName'] as String?) ?? 'Unknown package',
            ),
            trailing: Chip(
              label: Text(
                !compatible
                    ? 'Incompatible'
                    : inspection['signerTrusted'] == true
                    ? 'Trusted · not loaded'
                    : 'Review signer',
              ),
            ),
          ),
          _detail(
            'Version',
            inspection['versionName']?.toString() ?? 'Unknown',
          ),
          _detail(
            'Source API',
            inspection['apiVersion']?.toString() ?? 'Missing',
          ),
          _detail('Language', inspection['language']?.toString() ?? 'und'),
          _detail(
            'Capabilities',
            ((inspection['capabilities'] as List<Object?>?) ?? const [])
                .join(', ')
                .ifEmpty('Not declared'),
          ),
          if (inspection['contentWarning'] case final String warning)
            _detail('Content warning', warning),
          if (!compatible)
            const ListTile(
              leading: Icon(Icons.warning_amber_outlined),
              title: Text(
                'This APK does not declare the supported ComicShelf source API.',
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Signing certificate SHA-256',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          for (final fingerprint
              in ((inspection['signerFingerprints'] as List<Object?>?) ??
                      const [])
                  .whereType<String>())
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: SelectableText(fingerprint),
              subtitle: Text(
                _trustedSigners.contains(fingerprint)
                    ? 'Trusted on this device'
                    : 'Not trusted',
              ),
              trailing: _trustedSigners.contains(fingerprint)
                  ? IconButton(
                      tooltip: 'Revoke signer trust',
                      onPressed: () => _revokeSigner(fingerprint),
                      icon: const Icon(Icons.remove_circle_outline),
                    )
                  : IconButton(
                      tooltip: 'Trust signer',
                      onPressed: compatible
                          ? () => _trustSigner(fingerprint)
                          : null,
                      icon: const Icon(Icons.verified_user_outlined),
                    ),
            ),
          const SizedBox(height: 8),
          Text(
            (inspection['securityNotice'] as String?) ?? '',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (_trustedSigners.isNotEmpty) ...[
          const Divider(),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Trusted signers on this device'),
          ),
          for (final fingerprint in _trustedSigners)
            ListTile(
              dense: true,
              title: SelectableText(fingerprint),
              trailing: IconButton(
                tooltip: 'Revoke signer trust',
                onPressed: () => _revokeSigner(fingerprint),
                icon: const Icon(Icons.remove_circle_outline),
              ),
            ),
        ],
      ],
    );
  }

  Widget _detail(String label, String value) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value),
  );
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
