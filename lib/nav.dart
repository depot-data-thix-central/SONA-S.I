// lib/nav.dart
// ============================================================================
// APP ROUTES — THIX ID CENTRAL (version nettoyée)
// ============================================================================
// Routes conservées :
//   1. CORE, AUTH & MAIN
//   2. BILLING (NYIKA IA)
//   3. PORTFOLIO / NYIKA IA
// ============================================================================

import 'package:flutter/material.dart';

/// Navigator root partagé (GoRouter + GlobalCallListener)
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class AppRoutes {
  // ═══════════════════════════════════════════════════════════════════
  // 1. CORE, AUTH & MAIN
  // ═══════════════════════════════════════════════════════════════════
  static const String start               = '/start';
  static const String home                = '/';
  static const String login               = '/login';
  static const String personalReg         = '/personal-reg';
  static const String enterpriseReg       = '/enterprise-reg';
  static const String enterprise          = '/enterprise';
  static const String payment             = '/payment';
  static const String activationReceipt   = '/activation-receipt';
  static const String publicProfile       = '/public-profile';
  static const String userDashboard       = '/dashboard';
  static const String enterpriseDashboard = '/enterprise-dashboard';
  static const String enterprisePortalBasePath = '/company';
  static const String certification       = '/certification';
  static const String vault               = '/vault';
  static const String settings            = '/settings';
  static const String profile             = '/profile';
  static const String homeSwipe           = '/home-swipe';

  static String enterprisePortalBase(String slug) => '$enterprisePortalBasePath/$slug';
  static String enterprisePortalDashboard(String slug, String section) =>
      '/company/$slug/dashboard/$section';

  // ═══════════════════════════════════════════════════════════════════
  // 2. BILLING (NYIKA IA)
  // ═══════════════════════════════════════════════════════════════════
  static const String billing             = '/billing';

  // ═══════════════════════════════════════════════════════════════════
  // 3. PORTFOLIO / NYIKA IA
  // ═══════════════════════════════════════════════════════════════════
  static const String portfolio           = '/portfolio';
  static const String thixIa              = '/thix-ia';
  static const String thixIaCreateProject = '/thix-ia/create-project';
  static const String thixIaProjects      = '/thix-ia/projects';
  static const String thixIaProjectDetail = '/thix-ia/project/:code';
  static const String thixIaBusiness      = '/thix-ia/project/:code/business';
  static const String thixIaExecution     = '/thix-ia/project/:code/execution';
  static const String thixIaStrategy      = '/thix-ia/project/:code/strategy';
  static const String thixIaDocuments     = '/thix-ia/project/:code/documents';
  static const String thixIaReports       = '/thix-ia/project/:code/reports';
  static const String thixIaDesign        = '/thix-ia/project/:code/design';
  static const String thixIaChat          = '/thix-ia/project/:code/chat';
  static const String thixIaResearch      = '/thix-ia/project/:code/research';

  static String thixIaProjectDetailPath(String code) => '/thix-ia/project/$code';
  static String thixIaBusinessPath(String code)      => '/thix-ia/project/$code/business';
  static String thixIaExecutionPath(String code)     => '/thix-ia/project/$code/execution';
  static String thixIaStrategyPath(String code)      => '/thix-ia/project/$code/strategy';
  static String thixIaDocumentsPath(String code)     => '/thix-ia/project/$code/documents';
  static String thixIaReportsPath(String code)       => '/thix-ia/project/$code/reports';
  static String thixIaDesignPath(String code)        => '/thix-ia/project/$code/design';
  static String thixIaChatPath(String code)          => '/thix-ia/project/$code/chat';
  static String thixIaResearchPath(String code)      => '/thix-ia/project/$code/research';
}
