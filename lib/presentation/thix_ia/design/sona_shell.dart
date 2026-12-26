import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/thix_ia_routes.dart';
import 'sona_i18n.dart';
import 'sona_language.dart';
import 'sona_tokens.dart';

enum SxTab { home, projects }

class SxShell extends StatelessWidget {
  const SxShell({super.key, required this.tab, required this.child});
  final SxTab tab;
  final Widget child;

  void _go(BuildContext context, int i) {
    if (i != tab.index) context.go(i == 0 ? ThixIARoutes.home : ThixIARoutes.projects);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Sx.tablet;
    final items = [
      (Icons.space_dashboard_outlined, Sl.home.of(context)),
      (Icons.folder_open_rounded, Sl.projects.of(context)),
    ];
    return Scaffold(
      backgroundColor: Sx.white,
      body: SafeArea(
        child: Row(children: [
          if (wide)
            NavigationRail(
              backgroundColor: Sx.white,
              indicatorColor: Sx.mist,
              extended: width >= Sx.desktop,
              selectedIndex: tab.index,
              onDestinationSelected: (i) => _go(context, i),
              destinations: [
                for (final (icon, label) in items)
                  NavigationRailDestination(icon: Icon(icon), label: Text(label)),
              ],
            ),
          Expanded(
            child: Column(children: [
              const Align(alignment: AlignmentDirectional.centerEnd, child: SxLanguageButton()),
              Expanded(child: child),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              height: 64,
              backgroundColor: Sx.white,
              indicatorColor: Sx.mist,
              selectedIndex: tab.index,
              onDestinationSelected: (i) => _go(context, i),
              destinations: [
                for (final (icon, label) in items)
                  NavigationDestination(icon: Icon(icon), label: label),
              ],
            ),
    );
  }
}
