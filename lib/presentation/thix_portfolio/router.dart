import 'package:go_router/go_router.dart';
import 'pages/my_businesses_page.dart';
import 'pages/create_business_flow.dart';
import 'pages/business_studio_page.dart';
import 'pages/theme_studio_page.dart';
import 'pages/business_extras_studio.dart';
import 'pages/business_public_page.dart';

class ThixPortfolioRouter {
  static List<GoRoute> routes = [
    GoRoute(
      path: '/portfolio',
      builder: (_, __) => const MyBusinessesPage(),
    ),
    GoRoute(
      path: '/portfolio/create',
      builder: (_, __) => const CreateBusinessFlow(),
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
    GoRoute(
      path: '/portfolio/public/:thixId',
      builder: (_, s) => BusinessPublicPage(thixId: s.pathParameters['thixId']!),
    ),
  ];
}
