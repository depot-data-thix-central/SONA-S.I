// lib/services/storage_service.dart
//
// Point d'entrée unique pour tous les fichiers (Cloudflare R2).
// • upload  → Edge Function `upload-proxy` (JSON + base64) → R2 côté serveur
// • read    → Edge Function `r2-sign` (URL publique ou signée 5 min)
// • delete  → Edge Function `r2-sign`
//
// Pourquoi upload-proxy et pas PUT direct ?
//   Le PUT direct vers r2.cloudflarestorage.com déclenche des
//   HandshakeException sur certains Android / réseaux mobiles.
//   En passant par Supabase (qui fonctionne partout), on élimine
//   toute dépendance au téléphone / opérateur / TLS Android.
// ============================================================================
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  SupabaseClient get _client => Supabase.instance.client;

  /// Envoie un fichier vers Cloudflare R2 via l'Edge Function `upload-proxy`.
  ///
  /// Retourne :
  /// • l'URL publique R2 pour un bucket public
  ///   (`https://pub-xxx.r2.dev/<bucket>/<path>`)
  /// • la `key` R2 pour un bucket privé (`<bucket>/<path>`)
  Future<String> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final res = await _client.functions.invoke(
      'upload-proxy',
      body: {
        'bucket': bucket,
        'path': path,
        'contentType': contentType,
        'file_base64': base64Encode(bytes),
      },
    ).timeout(const Duration(minutes: 10));

    final data = res.data;

    if (res.status != 200 || data is! Map || data['error'] != null) {
      debugPrint('StorageService.upload error: ${res.status} $data');
      throw Exception('upload-proxy ${res.status}: $data');
    }

    final publicUrl = data['publicUrl'] as String?;
    final key = data['key'] as String?;

    if (publicUrl != null && publicUrl.isNotEmpty) return publicUrl;
    if (key != null && key.isNotEmpty) return key;

    throw Exception('upload-proxy: no url/key returned — $data');
  }

  /// URL de lecture :
  /// • bucket public  → URL publique directe
  /// • bucket privé   → URL signée valable 5 min
  Future<String> urlFor({
    required String bucket,
    required String path,
  }) async {
    final res = await _client.functions.invoke(
      'r2-sign',
      body: {
        'action': 'read',
        'bucket': bucket,
        'path': path,
      },
    ).timeout(const Duration(seconds: 15));

    final data = res.data;
    if (res.status != 200 || data is! Map || data['url'] == null) {
      throw Exception('r2-sign ${res.status}: $data');
    }
    return data['url'] as String;
  }

  /// Supprime un fichier R2 via `r2-sign`.
  Future<void> remove({
    required String bucket,
    required String path,
  }) async {
    final res = await _client.functions.invoke(
      'r2-sign',
      body: {
        'action': 'delete',
        'bucket': bucket,
        'path': path,
      },
    ).timeout(const Duration(seconds: 15));

    final data = res.data;
    if (res.status != 200 || data is! Map || data['ok'] != true) {
      debugPrint('StorageService.remove error: ${res.status} $data');
    }
  }
}
