import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';

const _versionUrl = 'https://www.humraazapp.com/version.json';
const _defaultApkUrl = 'https://github.com/chris332167-stack/humraaz-flutter/releases/latest/download/humraaz.apk';

Future<void> checkForAppUpdate(BuildContext context) async {
  try {
    final response = await http.get(Uri.parse(_versionUrl)).timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) return;
    final manifest = jsonDecode(response.body);
    if (manifest is! Map<String, dynamic>) return;
    final latestCode = int.tryParse('${manifest['latestVersionCode'] ?? ''}');
    final installed = await PackageInfo.fromPlatform();
    final installedCode = int.tryParse(installed.buildNumber) ?? 0;
    if (latestCode == null || latestCode <= installedCode || !context.mounted) return;

    final force = manifest['forceUpdate'] == true;
    final latestName = '${manifest['latestVersionName'] ?? 'New version'}';
    final notes = '${manifest['releaseNotes'] ?? 'Improvements and fixes are ready.'}';
    final apkUrl = '${manifest['apkUrl'] ?? _defaultApkUrl}';
    final uri = Uri.tryParse(apkUrl);
    if (uri == null || uri.scheme != 'https') return;

    await showDialog<void>(
      context: context,
      barrierDismissible: !force,
      builder: (dialogContext) => PopScope(
        canPop: !force,
        child: AlertDialog(
          icon: const Icon(Icons.system_update_alt, color: Palette.emerald, size: 32),
          title: Text('Humraaz $latestName is ready'),
          content: Text(notes, maxLines: 5, overflow: TextOverflow.ellipsis),
          actions: [
            if (!force) TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Later')),
            FilledButton.icon(
              onPressed: () async {
                final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
                if (!launched && dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Could not open the download link. Please try again later.')));
                }
              },
              icon: const Icon(Icons.download),
              label: const Text('Download Update'),
            ),
          ],
        ),
      ),
    );
  } catch (_) {
    // Update checks should never block app startup when the network is unavailable.
  }
}
