import 'dart:io' show Platform;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'providers.dart';
import 'util/json.dart';

/// Why the app may not be used right now (GET /app/config).
class AppBlock {
  const AppBlock.update(this.message, {this.storeUrl}) : maintenance = false;
  const AppBlock.maintenance(this.message)
    : maintenance = true,
      storeUrl = null;

  final bool maintenance;
  final String message;
  final String? storeUrl;

  /// Null when the app may run. [version] is the installed app version.
  static AppBlock? from(
    Map<String, dynamic> data,
    String version, {
    String platform = 'android',
  }) {
    final app = asMap(data['app']);
    final m = asMap(app['maintenance']);
    if (asBool(m['enabled'])) {
      return AppBlock.maintenance(
        asStr(m['message']) ??
            'We are doing some maintenance. Please try again soon.',
      );
    }
    final p = asMap(app[platform]);
    final min = asStr(p['min_version']);
    if (min != null && isOlder(version, min)) {
      return AppBlock.update(
        asStr(app['force_update_message']) ?? 'Please update to continue.',
        storeUrl: asStr(p['store_url']),
      );
    }
    return null;
  }

  /// "1.9.0" is older than "1.10.0"; anything unreadable never blocks.
  static bool isOlder(String version, String minimum) {
    List<int>? parts(String v) {
      final out = <int>[];
      for (final s in v.split('+').first.split('.')) {
        final n = int.tryParse(s.trim());
        if (n == null) return null;
        out.add(n);
      }
      return out;
    }

    final a = parts(version), b = parts(minimum);
    if (a == null || b == null) return false;
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x < y;
    }
    return false;
  }
}

final appVersionProvider = FutureProvider<String>(
  (_) async => (await PackageInfo.fromPlatform()).version,
);

/// `data` of GET /app/config, shared by the gate, sign-in and contact screens.
/// An empty map when it cannot be loaded; it is then asked for again after a
/// while, so a server that was down at start does not leave the Google button
/// and other settings missing until the app is reopened.
final appConfigProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  try {
    return (await ref.read(apiProvider).get('/app/config')).data;
  } catch (_) {
    final again = Timer(const Duration(seconds: 15), ref.invalidateSelf);
    ref.onDispose(again.cancel);
    return const {};
  }
}, retry: (_, _) => null);

/// Checked once at start (and on "Try again"), never in the middle of an exam.
/// Any failure means "carry on": a config problem must not lock students out.
final appBlockProvider = FutureProvider<AppBlock?>((ref) async {
  try {
    final version = await ref.watch(appVersionProvider.future);
    final data = await ref.watch(appConfigProvider.future);
    return AppBlock.from(
      data,
      version,
      platform: Platform.isIOS ? 'ios' : 'android',
    );
  } catch (_) {
    return null;
  }
}, retry: (_, _) => null);
