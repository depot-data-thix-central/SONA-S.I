// lib/services/chat/call_permission_helper.dart
//
// ============================================================================
// CALL PERMISSION HELPER v2.2 — Production Enterprise
// ============================================================================
//
// CHANGELOG v2.2 :
//   ✅ MODIFIÉ : `ensure()` demande UNIQUEMENT le micro et la caméra, 
//      via la popup système native (silencieux, pas de gros panneau bleu).
//   ✅ MODIFIÉ : `ensureAtStartup()` a été neutralisée. Elle ne bloque plus
//      l'application avec des popups au démarrage (batterie/téléphone).
//   ✅ CONSERVÉ : Toutes les méthodes privées de dialogue sont là, 
//      au cas où tu voudrais les réutiliser pour le mode SOS plus tard.
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:thix_id/core/theme/thix_design_policy.dart';
import 'package:thix_id/l10n/app_localizations.dart';
import 'package:thix_id/models/chat/call_status.dart';

// ============================================================================
// CONSTANTS
// ============================================================================
const double _kDialogIconSize = 30.0;
const double _kDialogBorderRadius = 20.0;
const double _kButtonBorderRadius = 12.0;
const double _kContentFontSize = 13.5;
const double _kContentLineHeight = 1.4;

// ============================================================================
// CALL PERMISSION HELPER
// ============================================================================

class CallPermissionHelper {
  CallPermissionHelper._();

  // ═══════════════════════════════════════════════════════════════════════
  // 1. PERMISSIONS AVANT APPEL (Appelé quand on clique sur "Appeler")
  // ═══════════════════════════════════════════════════════════════════════

  /// Vérifie et demande les permissions nécessaires selon le type d'appel.
  ///
  /// [context] : BuildContext pour afficher les dialogues.
  /// [type] : Type d'appel (audio = micro seul, vidéo = micro + caméra).
  ///
  /// Retourne `true` si toutes les permissions requises sont accordées.
  static Future<bool> ensure(BuildContext context, CallType type) async {
    debugPrint('[CallPermission] 🔐 ensure(type=${type.name})');

    // Sur Web, les permissions sont gérées par le navigateur directement
    if (kIsWeb) {
      debugPrint('[CallPermission] ℹ️ Web platform, skipping permission check');
      return true;
    }

    final l10n = AppLocalizations.of(context);

    // 1. Microphone (toujours requis pour un appel)
    // ✅ MODIFIÉ : On utilise la popup système native d'Android/iOS
    // (plus de grand panneau bleu personnalisé pour le micro)
    if (!await Permission.microphone.isGranted) {
      final micStatus = await Permission.microphone.request();
      if (!micStatus.isGranted) {
        debugPrint('[CallPermission] ❌ Microphone permission denied');
        if (context.mounted) {
          // On utilise notre dialogue personnalisé SEULEMENT si c'est refusé
          await _handlePermanentlyDenied(
            context: context,
            permission: Permission.microphone,
            title: l10n.t('permission_mic_title'),
            message: l10n.t('permission_mic_message'),
            deniedMessage: l10n.t('permission_denied_message'),
            icon: Icons.mic_rounded,
            permissionLabel: 'microphone',
          );
        }
        return false;
      }
    }

    // 2. Caméra (uniquement si appel vidéo)
    if (type == CallType.video) {
      if (!await Permission.camera.isGranted) {
        final camStatus = await Permission.camera.request();
        if (!camStatus.isGranted) {
          debugPrint('[CallPermission] ❌ Camera permission denied');
          if (context.mounted) {
            await _handlePermanentlyDenied(
              context: context,
              permission: Permission.camera,
              title: l10n.t('permission_cam_title'),
              message: l10n.t('permission_cam_message'),
              deniedMessage: l10n.t('permission_denied_message'),
              icon: Icons.videocam_rounded,
              permissionLabel: 'camera',
            );
          }
          return false;
        }
      }
    }

    debugPrint('[CallPermission] ✓ All call permissions granted');
    return true;
  }

  // ═══════════════════════════════════════════════════════════════════════
  // 2. PERMISSIONS SYSTÈME AU DÉMARRAGE (Désactivé pour le moment)
  // ═══════════════════════════════════════════════════════════════════════

  /// ✅ MODIFIÉ v2.2 : Cette fonction ne fait PLUS RIEN.
  /// Elle est gardée pour ne pas casser les appels dans le code principal.
  static Future<bool> ensureAtStartup(BuildContext context) async {
    debugPrint('[CallPermission] ⏭️ ensureAtStartup() neutralisé (pas de popup au démarrage)');
    return true; 
    
    /* 
    // --- ANCIEN CODE CONSERVÉ POUR RÉFÉRENCE FUTURE ---
    if (kIsWeb) return true;
    if (!_isAndroid()) return true;

    final l10n = AppLocalizations.of(context);
    var allOk = true;

    // 1. Notifications
    if (await Permission.notification.status.isDenied) {
      final result = await _showPermissionDialog(...);
      if (result == true) await Permission.notification.request();
    }

    // 2. Téléphone
    if (await Permission.phone.status.isDenied) {
      final result = await _showPermissionDialog(...);
      if (result == true) await Permission.phone.request();
    }
    
    // ... (le reste du code des permissions système)
    */
  }

  // ═══════════════════════════════════════════════════════════════════════
  // HELPERS PRIVÉS (Gestion des erreurs)
  // ═══════════════════════════════════════════════════════════════════════

  static bool _isAndroid() {
    try {
      return defaultTargetPlatform == TargetPlatform.android;
    } catch (_) {
      return false;
    }
  }

  /// Gère le cas "permanently denied" : explique + propose d'ouvrir les réglages OS.
  static Future<bool> _handlePermanentlyDenied({
    required BuildContext context,
    required Permission permission,
    required String title,
    required String message,
    required String deniedMessage,
    required IconData icon,
    required String permissionLabel,
  }) async {
    if (!context.mounted) return false;

    final l10n = AppLocalizations.of(context);
    debugPrint('[CallPermission] ⚠️ $permissionLabel permanently denied');

    final openSettings = await _showPermissionDialog(
      context: context,
      title: title,
      message: '$message\n\n$deniedMessage',
      icon: icon,
      confirmLabel: l10n.t('permission_open_settings'),
      cancelLabel: l10n.t('permission_cancel'),
      isDestructive: true,
    );

    if (openSettings == true) {
      debugPrint('[CallPermission] 🔧 Opening app settings');
      HapticFeedback.mediumImpact();
      await openAppSettings();

      if (!context.mounted) return false;
      await Future.delayed(const Duration(milliseconds: 300));

      final newStatus = await permission.status;
      return newStatus.isGranted;
    }

    return false;
  }

  // ── WIDGET PRIVÉ : DIALOGUE DE PERMISSION (Le panneau bleu) ─────────────
  // ⚠️ Ce widget n'est maintenant plus appelé que si l'utilisateur
  // refuse la permission système et a coché "Ne plus demander".
  static Future<bool?> _showPermissionDialog({
    required BuildContext context,
    required String title,
    required String message,
    required IconData icon,
    required String confirmLabel,
    required String cancelLabel,
    required bool isDestructive,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black54,
      builder: (ctx) => _PermissionDialog(
        title: title,
        message: message,
        icon: icon,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        isDestructive: isDestructive,
      ),
    );
  }
}

// ============================================================================
// PERMISSION DIALOG WIDGET (Le panneau bleu)
// ============================================================================

class _PermissionDialog extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final String confirmLabel;
  final String cancelLabel;
  final bool isDestructive;

  const _PermissionDialog({
    required this.title,
    required this.message,
    required this.icon,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.isDestructive,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: '$title. $message',
      child: AlertDialog(
        backgroundColor: ThixPolicy.primaryDeep,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_kDialogBorderRadius),
        ),
        icon: Icon(
          icon,
          color: ThixPolicy.primary,
          size: _kDialogIconSize,
        ),
        title: Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: ThixPolicy.titleStyle.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: ThixPolicy.bodyStyle.copyWith(
            color: ThixPolicy.textOnDark.withOpacity(0.75),
            fontSize: _kContentFontSize,
            height: _kContentLineHeight,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Semantics(
            button: true,
            label: cancelLabel,
            child: TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                Navigator.pop(context, false);
              },
              child: Text(
                cancelLabel,
                style: TextStyle(
                  color: ThixPolicy.textOnDark.withOpacity(0.75),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: confirmLabel,
            child: ElevatedButton(
              onPressed: () {
                HapticFeedback.mediumImpact();
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isDestructive ? ThixPolicy.gold : Colors.white,
                foregroundColor: ThixPolicy.primaryDeep,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(_kButtonBorderRadius),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              child: Text(
                confirmLabel,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
