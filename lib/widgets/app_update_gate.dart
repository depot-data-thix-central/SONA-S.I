// SONA S.I — Gate de mise à jour : bannière souple (snooze 24 h) ou overlay forcé.
// Se branche dans le builder de MaterialApp.router → couvre tout, invités inclus.
import 'package:flutter/material.dart';
import '../core/theme/sona_violet.dart';
import '../services/app_update_service.dart';

class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate({super.key, required this.child});
  final Widget child;
  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate> with WidgetsBindingObserver {
  final _service = AppUpdateService();
  AppUpdateInfo _info = AppUpdateInfo.none;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check({bool force = false}) async {
    if (_checking) return;
    if (!force && _info.forced) return; // déjà en mode forcé : inutile
    if (!force && !await _service.shouldCheck()) return;
    setState(() => _checking = true);
    try {
      final info = await _service.check();
      if (mounted) setState(() => _info = info);
    } catch (_) {
      // Silencieux : la mise à jour ne doit jamais bloquer l'app.
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_info.forced) return _ForceUpdate(info: _info, service: _service);
    return Stack(children: [
      widget.child,
      if (_info.available)
        Positioned(
          top: 0, left: 0, right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [SonaViolet.primary, SonaViolet.primary2]),
                    borderRadius: BorderRadius.circular(SonaViolet.rMd),
                    boxShadow: SonaViolet.shadow(0.25),
                  ),
                  child: Row(children: [
                    const Icon(Icons.system_update_alt_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nouvelle version ${_info.latestVersion} disponible sur le Play Store',
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: SonaViolet.label(size: 12, c: Colors.white, w: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await _service.snooze(_info.latestVersion);
                        if (mounted) setState(() => _info = AppUpdateInfo.none);
                      },
                      child: Text('Plus tard',
                          style: SonaViolet.label(size: 11.5, c: Colors.white.withValues(alpha: 0.85))),
                    ),
                    const SizedBox(width: 2),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white, foregroundColor: SonaViolet.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        minimumSize: const Size(0, 34),
                      ),
                      onPressed: () => _service.openStore(_info.storeUrl),
                      child: Text('Mettre à jour', style: SonaViolet.label(size: 11.5, w: FontWeight.w800)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _ForceUpdate extends StatelessWidget {
  const _ForceUpdate({required this.info, required this.service});
  final AppUpdateInfo info;
  final AppUpdateService service;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Material(
          color: SonaViolet.bg,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 64, height: 64,
                      decoration: const BoxDecoration(color: SonaViolet.lavender, shape: BoxShape.circle),
                      child: const Icon(Icons.system_update_alt_rounded, size: 30, color: SonaViolet.primary),
                    ),
                    const SizedBox(height: 16),
                    Text('Mise à jour requise', style: SonaViolet.display(size: 18)),
                    const SizedBox(height: 8),
                    Text(
                      'La version ${info.latestVersion} de SONA est nécessaire pour continuer '
                      '(vous avez ${info.currentVersion}).',
                      textAlign: TextAlign.center,
                      style: SonaViolet.body(size: 12.5, c: SonaViolet.ink, h: 1.5),
                    ),
                    if (info.notes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white, borderRadius: BorderRadius.circular(SonaViolet.rSm),
                          border: Border.all(color: SonaViolet.line),
                        ),
                        child: Text(info.notes,
                            maxLines: 6, overflow: TextOverflow.ellipsis,
                            style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: VButton(
                        label: 'Mettre à jour sur le Play Store',
                        icon: Icons.shop_rounded,
                        expanded: true,
                        onTap: () => service.openStore(info.storeUrl),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}
