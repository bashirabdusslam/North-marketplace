// In-app update check for the Android APK published on GitHub Releases.
//
// Each CI build publishes a release tagged `app-<run_number>` whose APK is
// built with `--build-number=<run_number>`. On start we compare the latest
// release number with our own build number and offer the newer APK.
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const _latestReleaseUrl =
    'https://api.github.com/repos/bashirabdusslam/North-marketplace/releases?per_page=30';

class AppUpdate {
  final int buildNumber;
  final String version;
  final String apkUrl;
  final String notes;
  const AppUpdate(this.buildNumber, this.version, this.apkUrl, this.notes);
}

/// Returns a newer release if one exists, otherwise null. Never throws.
Future<AppUpdate?> fetchAvailableUpdate() async {
  try {
    if (kIsWeb || !Platform.isAndroid) return null;
    final info = await PackageInfo.fromPlatform();
    final current = int.tryParse(info.buildNumber) ?? 0;

    final res = await http.get(Uri.parse(_latestReleaseUrl), headers: {
      'Accept': 'application/vnd.github+json',
    }).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;

    final list = jsonDecode(res.body) as List;
    Map<String, dynamic>? data;
    int? latest;
    for (final r in list) {
      final m = r as Map<String, dynamic>;
      final t = (m['tag_name'] ?? '') as String;
      if (!t.startsWith('app-') || m['draft'] == true) continue;
      final n = int.tryParse(t.substring(4));
      if (n != null && (latest == null || n > latest)) { latest = n; data = m; }
    }
    if (data == null) return null;
    if (latest == null || latest <= current) return null;

    final assets = (data['assets'] as List?) ?? const [];
    String? apkUrl;
    for (final a in assets) {
      final m = a as Map<String, dynamic>;
      final name = (m['name'] ?? '') as String;
      if (name.endsWith('.apk')) {
        apkUrl = m['browser_download_url'] as String?;
        if (name == 'north-marketplace.apk') break;
      }
    }
    if (apkUrl == null) return null;
    return AppUpdate(latest, '1.0.$latest', apkUrl, (data['body'] ?? '') as String);
  } catch (_) {
    return null; // fail silently (offline, rate limit, etc.)
  }
}

/// Checks for an update and, if one exists, shows a dialog.
Future<void> checkForAppUpdate(BuildContext context) async {
  final update = await fetchAvailableUpdate();
  if (update == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('New version available'),
      content: Text(
          'Version ${update.version} of North Marketplace is ready. '
          'Tap Update to download it, then open the file to install.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Later')),
        FilledButton(
          onPressed: () async {
            Navigator.of(ctx).pop();
            try {
              await launchUrl(Uri.parse(update.apkUrl),
                  mode: LaunchMode.externalApplication);
            } catch (_) {}
          },
          child: const Text('Update'),
        ),
      ],
    ),
  );
}

/// Wraps the app and runs the update check once after the first frame.
class UpdateChecker extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;
  const UpdateChecker({super.key, required this.child, required this.navigatorKey});
  @override
  State<UpdateChecker> createState() => _UpdateCheckerState();
}

class _UpdateCheckerState extends State<UpdateChecker> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(seconds: 2));
      final ctx = widget.navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) await checkForAppUpdate(ctx);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
