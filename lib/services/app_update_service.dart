// SONA S.I — Play Update Watch : comparaison version installée vs app_releases.
// Zéro dépendance neuve : package_info_plus, supabase_flutter, shared_preferences,
// connectivity_plus, url_launcher (déjà au pubspec).
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


class AppUpdateInfo {
  const AppUpdateInfo({
    required this.available, this.forced = false,
    this.latestVersion = '', this.notes = '', this.currentVersion = '',
    this.storeUrl = 'https://play.google.com/store/apps/details?id=com.sona.ai',
  });
  final bool available, forced;
  final String latestVersion, notes, currentVersion, storeUrl;
  static const none = AppUpdateInfo(available: false);
}

class AppUpdateService {
  static const _snoozePrefix = 'update_snoozed_';
  static const _lastCheckKey = 'update_last_check';

  /// Compare deux noms de version ("1.2.3") — partie numérique uniquement.
  static int compareSemver(String a, String b) {
    List<int> parts(String v) => v
        .split('+').first.split('-').first.split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final pa = parts(a), pb = parts(b);
    for (var i = 0; i < 3; i++) {
      final x = i < pa.length ? pa[i] : 0, y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  Future<AppUpdateInfo> check({bool ignoreSnooze = false}) async {
    // Play Store = Android uniquement (l'APK sideloadé est Android aussi ✅).
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return AppUpdateInfo.none;
    final conn = await Connectivity().checkConnectivity();
    if (conn.contains(ConnectivityResult.none)) return AppUpdateInfo.none;

    final info = await PackageInfo.fromPlatform();
    final currentCode = int.tryParse(info.buildNumber) ?? 0;
    final currentName = info.version;

    // Lecture directe (policy anon → fonctionne aussi pour les invités).
    final rows = await Supabase.instance.client
        .from('app_releases')
        .select('version_name, version_code, min_version_code, release_notes, store_url')
        .eq('package_name', 'com.sona.ai')
        .order('detected_at', ascending: false)
        .limit(5);

    // Choisit la "meilleure" release : code connu le plus haut, sinon semver max.
    Map<String, dynamic>? best;
    for (final r in (rows as List).whereType<Map>()) {
      if (best == null) { best = Map<String, dynamic>.from(r); continue; }
      final bc = best['version_code'], rc = r['version_code'];
      final better = (bc is num && rc is num)
          ? rc > bc
          : compareSemver(r['version_name'].toString(), best['version_name'].toString()) > 0;
      if (better) best = Map<String, dynamic>.from(r);
    }
    if (best == null) return AppUpdateInfo.none;

    final latestName = best['version_name'].toString();
    final latestCode = best['version_code'] is num ? (best['version_code'] as num).toInt() : null;
    final minCode = best['min_version_code'] is num ? (best['min_version_code'] as num).toInt() : null;

    final newer = (latestCode != null && currentCode > 0)
        ? latestCode > currentCode
        : compareSemver(latestName, currentName) > 0;
    final forced = minCode != null && currentCode > 0 && currentCode < minCode;
    if (!newer && !forced) return AppUpdateInfo.none;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastCheckKey, DateTime.now().millisecondsSinceEpoch);
    if (!forced && !ignoreSnooze) {
      final snoozed = prefs.getInt('$_snoozePrefix$latestName') ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - snoozed < const Duration(hours: 24).inMilliseconds) {
        return AppUpdateInfo.none;
      }
    }
    return AppUpdateInfo(
      available: true, forced: forced,
      latestVersion: latestName, currentVersion: currentName,
      notes: best['release_notes']?.toString() ?? '',
      storeUrl: best['store_url']?.toString() ?? AppUpdateInfo.none.storeUrl,
    );
  }

  Future<void> snooze(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_snoozePrefix$version', DateTime.now().millisecondsSinceEpoch);
  }

  /// Throttle : vrai si le dernier check date de plus de 6 h (ou jamais).
  Future<bool> shouldCheck() async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(_lastCheckKey) ?? 0;
    return DateTime.now().millisecondsSinceEpoch - last > const Duration(hours: 6).inMilliseconds;
  }

  Future<void> openStore(String httpsUrl) async {
    final market = Uri.parse('market://details?id=com.sona.ai');
    try {
      if (await launchUrl(market, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    await launchUrl(Uri.parse(httpsUrl), mode: LaunchMode.externalApplication);
  }
}
