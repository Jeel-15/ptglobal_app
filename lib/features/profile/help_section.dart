import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/theme.dart';
import '../../dev/dev_trigger.dart';
import 'profile_widgets.dart';

/// Legal links (website pages). Store reviewers and parents expect privacy,
/// terms and refund links inside the app.
class HelpSection extends StatelessWidget {
  const HelpSection({super.key});

  static const links = [
    (Icons.privacy_tip_rounded, 'Privacy policy', '/privacy'),
    (Icons.gavel_rounded, 'Terms & conditions', '/terms'),
    (
      Icons.currency_rupee_rounded,
      'Cancellation & refund',
      '/cancellation-refund',
    ),
    (Icons.info_rounded, 'About PTGLOBALEDU', '/about'),
    (Icons.public_rounded, 'Country profiles', '/country'),
    (Icons.brush_rounded, 'Kalakriti', '/kalakriti'),
  ];

  /// What school and college staff see: the legal and about pages only. The
  /// country and Kalakriti pages are contest content for students.
  static final staffLinks = [
    for (final l in links)
      if (l.$3 != '/country' && l.$3 != '/kalakriti') l,
  ];

  static Future<void> open(String path) => launchUrl(
    Uri.parse(Env.webUrl(path)),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) => ProfileGroup(
    children: [
      for (final (icon, label, path) in links)
        ProfileRow(
          icon: icon,
          title: label,
          tint: Ptg.tintNavy,
          color: Ptg.navy,
          trailing: Icons.open_in_new_rounded,
          onTap: () => open(path),
        ),
    ],
  );
}

/// App version line (also the hidden developer-screen trigger).
class VersionLine extends StatelessWidget {
  const VersionLine({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<PackageInfo>(
    future: PackageInfo.fromPlatform(),
    builder: (_, s) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: DevTapTrigger(
          child: Text(
            s.hasData
                ? 'PTGLOBALEDU v${s.data!.version} (${s.data!.buildNumber})'
                : 'PTGLOBALEDU',
            style: PtgText.body(12, color: Ptg.muted, weight: 700),
          ),
        ),
      ),
    ),
  );
}
