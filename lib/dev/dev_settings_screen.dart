import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/env.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../features/splash/splash_screen.dart';
import 'dev_config.dart';

/// Hidden developer screen: change the API base URL at runtime (LAN IP,
/// ngrok, staging...) without rebuilding. Saved on the device.
///
/// Open: tap the owl on the sign-in screen, or the version text in
/// Profile > Help, 7 times. Not shipped when built with DEV_TOOLS=false.
class DevSettingsScreen extends ConsumerStatefulWidget {
  const DevSettingsScreen({super.key});

  @override
  ConsumerState<DevSettingsScreen> createState() => _DevSettingsScreenState();
}

class _DevSettingsScreenState extends ConsumerState<DevSettingsScreen> {
  late final TextEditingController _ctrl = TextEditingController(
    text: Env.apiBase,
  );
  ProbeResult? _probe;
  bool _testing = false;
  bool _applying = false;
  String? _error;

  static const _presets = <(String, String)>[
    ('Beta server', 'https://beta.ptglobaledu.com/api/v1'),
    ('Local via adb reverse', 'http://127.0.0.1:8000/api/v1'),
    ('Emulator', 'http://10.0.2.2:8000/api/v1'),
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String? _normalized() {
    try {
      final v = DevConfig.normalize(_ctrl.text);
      setState(() => _error = null);
      return v;
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return null;
    }
  }

  Future<void> _test() async {
    final url = _normalized();
    if (url == null) return;
    setState(() {
      _testing = true;
      _probe = null;
    });
    final r = await DevConfig.probe(url);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _probe = r;
      _ctrl.text = url;
    });
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(title, style: PtgText.display(21)),
          content: Text(body, style: PtgText.body(15, color: Ptg.muted)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Cancel', style: PtgText.body(15, weight: 800)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(
                'Continue',
                style: PtgText.body(15, weight: 800, color: Ptg.tealDark),
              ),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _apply(String? url) async {
    if (_applying) return;
    final ok = await _confirm(
      url == null ? 'Use the build default?' : 'Switch server?',
      'You will be signed out and the app restarts at the splash screen, '
      'because the current login belongs to the old server.',
    );
    if (!ok || !mounted) return;
    setState(() => _applying = true);
    final prefs = ref.read(prefsProvider);
    await DevConfig.save(prefs, url);
    Env.setApiOverride(url);
    ref.read(apiProvider).setBaseUrl(Env.apiBase);
    await ref.read(sessionProvider.notifier).clearLocal();
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SplashScreen()),
        (_) => false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final override = Env.apiOverride;
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Developer', style: PtgText.display(22)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          _Card(
            title: 'Active API',
            children: [
              SelectableText(
                Env.apiBase,
                style: PtgText.body(15, weight: 800, color: Ptg.tealDark),
              ),
              const SizedBox(height: 6),
              Text(
                override == null
                    ? 'Source: build default (--dart-define API_BASE_URL)'
                    : 'Source: override saved on this device',
                style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
              ),
              if (override != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Build default: ${Env.buildApiBase}',
                  style: PtgText.body(12, color: Ptg.muted, weight: 700),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          _Card(
            title: 'Base API URL',
            children: [
              TextField(
                controller: _ctrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (_) {
                  if (_probe != null || _error != null) {
                    setState(() {
                      _probe = null;
                      _error = null;
                    });
                  }
                },
                style: PtgText.body(15, weight: 700),
                decoration: InputDecoration(
                  hintText: 'https://abcd-12-34.ngrok-free.app',
                  errorText: _error,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Paste',
                    icon: const Icon(Icons.content_paste_rounded),
                    onPressed: () async {
                      final d = await Clipboard.getData('text/plain');
                      if (d?.text != null) {
                        setState(() => _ctrl.text = d!.text!.trim());
                      }
                    },
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Ptg.line, width: 1.5),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Ptg.line, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Paste an ngrok / LAN address. "https://" and "/api/v1" are added if missing.',
                style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _presets)
                    ActionChip(
                      label: Text(p.$1),
                      onPressed: () => setState(() => _ctrl.text = p.$2),
                    ),
                  ActionChip(
                    label: const Text('Build default'),
                    onPressed: () =>
                        setState(() => _ctrl.text = Env.buildApiBase),
                  ),
                ],
              ),
              if (_probe != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _probe!.ok ? Ptg.tintTeal : Ptg.dangerTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _probe!.ok
                            ? Icons.check_circle_rounded
                            : Icons.error_rounded,
                        color: _probe!.ok ? Ptg.tealDark : Ptg.dangerDark,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _probe!.message,
                          style: PtgText.body(
                            13.5,
                            weight: 800,
                            color: _probe!.ok ? Ptg.tealDark : Ptg.dangerDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ChunkyButton.secondary(
                label: 'Test connection',
                icon: Icons.wifi_tethering_rounded,
                height: 48,
                onPressed: _testing ? null : _test,
              ),
              const SizedBox(height: 10),
              ChunkyButton(
                label: 'Save & use this URL',
                icon: Icons.save_rounded,
                height: 50,
                loading: _applying,
                onPressed: () {
                  final u = _normalized();
                  if (u != null) _apply(u);
                },
              ),
              if (override != null) ...[
                const SizedBox(height: 10),
                ChunkyButton.secondary(
                  label: 'Reset to build default',
                  icon: Icons.restart_alt_rounded,
                  height: 48,
                  onPressed: () => _apply(null),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Hidden screen for testers/developers. Production builds use '
            '--dart-define=DEV_TOOLS=false and do not contain it.',
            style: PtgText.body(12, color: Ptg.muted, weight: 700),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: PtgText.display(17, weight: 700)),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}
