import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';

/// رقم النسخة دي (بيتحط وقت البناء في GitHub Actions)
const appBuild = int.fromEnvironment('BUILD');

/// بيشوف لو فيه نسخة أحدث من التطبيق على لينك التحميل، ويعرض زرار تحديث.
Future<void> checkForUpdate(BuildContext context) async {
  if (kIsWeb || !Platform.isAndroid || appBuild == 0) return;
  try {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    final req = await c.getUrl(Uri.parse('https://api.github.com/repos/bishoyloza-sketch/shamamsa-app/releases/latest'));
    req.headers.set('Accept', 'application/vnd.github+json');
    final res = await req.close().timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return;
    final j = jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
    final latest = int.tryParse((j['tag_name'] as String? ?? '').replaceAll('v', '')) ?? 0;
    if (latest <= appBuild) return;
    final assets = (j['assets'] as List? ?? []).cast<Map<String, dynamic>>();
    final apk = assets.firstWhere((a) => RegExp(r'^shamamsa-v\d+\.apk$').hasMatch(a['name'] as String? ?? ''), orElse: () => assets.isEmpty ? {} : assets.first);
    final url = apk['browser_download_url'] as String?;
    if (url == null || !context.mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('في تحديث جديد ✨', style: TextStyle(color: C.wine, fontWeight: FontWeight.w800)),
        content: const Text('نزلت نسخة أحدث من التطبيق.\nدوس «حدّث دلوقتي»، ولما التحميل يخلص افتح الملف ودوس «تحديث».', style: TextStyle(height: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('بعدين', style: TextStyle(color: C.muted))),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            },
            child: const Text('حدّث دلوقتي'),
          ),
        ],
      ),
    );
  } catch (_) {}
}
