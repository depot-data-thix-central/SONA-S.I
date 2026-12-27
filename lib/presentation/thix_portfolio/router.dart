import 'package:go_router/go_router.dart';
import 'pages/my_businesses_page.dart';
import 'pages/create_business_flow.dart';
import 'pages/business_studio_page.dart';
import 'pages/theme_studio_page.dart';
import 'pages/business_extras_studio.dart';
import 'pages/business_public_page.dart';

class ThixPortfolioRouter {
  static List<GoRoute> routes = [
    // ═══════════════════════════════════════════════════════════
    // Routes utilisées par le code thix_portfolio (chemins historiques)
    // ═══════════════════════════════════════════════════════════

    // /b/:thixId → page publique d'une entreprise
    GoRoute(
      path: '/b/:thixId',
      builder: (_, s) => BusinessPublicPage(thixId: s.pathParameters['thixId']!),
    ),

    // /business → liste des entreprises
    GoRoute(
      path: '/business',
      builder: (_, __) => const MyBusinessesPage(),
    ),

    // /business/create → flow de création
    GoRoute(
      path: '/business/create',
      builder: (_, __) => const CreateBusinessFlow(),
    ),

    // /business/theme → redirection vers la liste ou accueil si pas d'id
    // /business/theme/:id → studio thème
    GoRoute(
      path: '/business/theme',
      builder: (_, __) => const MyBusinessesPage(),
    ),
    GoRoute(
      path: '/business/theme/:id',
      builder: (_, s) => ThemeStudioPage(businessId: s.pathParameters['id']!),
    ),

    // /business/edit/:id → studio complet
    GoRoute(
      path: '/business/edit/:id',
      builder: (_, s) => BusinessStudioPage(businessId: s.pathParameters['id']!),
    ),

    // /business/:id/extras → extras (facultatif)
    GoRoute(
      path: '/business/:id/extras',
      builder: (_, s) => BusinessExtrasStudioCard(businessId: s.pathParameters['id']!),
    ),

    // /business/:id → fallback studio
    GoRoute(
      path: '/business/:id',
      builder: (_, s) => BusinessStudioPage(businessId: s.pathParameters['id']!),
    ),

    // ═══════════════════════════════════════════════════════════
    // Routes SONA (/portfolio/*) — accès depuis l'app
    // ═══════════════════════════════════════════════════════════

    GoRoute(path: '/portfolio', builder: (_, __) => const MyBusinessesPage()),
    GoRoute(path: '/portfolio/create', builder: (_, __) => const CreateBusinessFlow()),
    GoRoute(
      path: '/portfolio/public/:thixId',
      builder: (_, s) => BusinessPublicPage(thixId: s.pathParameters['thixId']!),
    ),
    GoRoute(
      path: '/portfolio/business/:businessId',
      builder: (_, s) => BusinessStudioPage(businessId: s.pathParameters['businessId']!),
    ),
    GoRoute(
      path: '/portfolio/business/:businessId/theme',
      builder: (_, s) => ThemeStudioPage(businessId: s.pathParameters['businessId']!),
    ),
    GoRoute(
      path: '/portfolio/business/:businessId/extras',
      builder: (_, s) => BusinessExtrasStudioCard(businessId: s.pathParameters['businessId']!),
    ),
  ];
}
