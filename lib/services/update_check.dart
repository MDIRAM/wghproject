import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_config.dart';

Future<void> checkForUpdate(NavigatorState navigator) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final download = Uri.parse('${ApiConfig.baseUrl}/download');
  late final String version;
  try {
    final installed = await PackageInfo.fromPlatform();
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/landing/release.json'),
          headers: {'Cache-Control': 'no-cache'},
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return;
    final release = jsonDecode(response.body) as Map<String, dynamic>;
    if ((release['code'] as int) <= int.parse(installed.buildNumber)) return;
    version = release['version'] as String;
    // The website can be deployed before the matching APK is uploaded.
    final apk = await http.head(download).timeout(const Duration(seconds: 6));
    if (apk.statusCode != 200 ||
        apk.contentLength != (release['bytes'] as int) ||
        apk.headers['content-type'] !=
            'application/vnd.android.package-archive') {
      return;
    }
  } catch (_) {
    // Offline readers can continue without an update check.
    return;
  }
  if (!navigator.mounted) return;
  final open = await showDialog<bool>(
    context: navigator.overlay!.context,
    builder: (context) => AlertDialog(
      title: const Text('Update WGH tersedia'),
      content: Text(
        'Versi $version sudah bisa diunduh. Buka file APK setelah selesai mengunduh untuk memperbarui aplikasi.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Nanti'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Unduh update'),
        ),
      ],
    ),
  );
  if (open != true) return;
  try {
    if (await launchUrl(download, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Show the manual link when no browser is available.
  }
  if (navigator.mounted) {
    ScaffoldMessenger.of(navigator.context)
        .showSnackBar(SnackBar(content: Text('Buka $download di browser.')));
  }
}
