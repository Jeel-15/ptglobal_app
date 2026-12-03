import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/providers.dart';
import 'dev/dev_config.dart';
import 'core/theme.dart';
import 'features/splash/splash_screen.dart';
import 'features/staff/ui/admin_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  // Session is restored before the first frame so the splash already knows
  // whether to land on Home or onboarding (works offline).
  final prefs = await SharedPreferences.getInstance();
  DevConfig.applySaved(prefs); // no-op unless DEV_TOOLS is on
  final container = ProviderContainer(
    overrides: [prefsProvider.overrideWithValue(prefs)],
  );
  await container.read(sessionProvider.notifier).restore();

  runApp(
    UncontrolledProviderScope(container: container, child: const PtgApp()),
  );
}

class PtgApp extends ConsumerWidget {
  const PtgApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Staff work in an admin panel; students and visitors get the student app.
    // Set here so pushed screens, dialogs and sheets follow too.
    final staff = ref.watch(
      sessionProvider.select((s) => s.signedIn && (s.user?.isStaff ?? false)),
    );
    return MaterialApp(
      title: 'PTGLOBALEDU',
      debugShowCheckedModeBanner: false,
      theme: staff ? buildAdminTheme() : buildPtgTheme(),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ),
        child: child!,
      ),
      home: const SplashScreen(),
    );
  }
}
