// lib/presentation/billing/billing_routes.dart

import 'package:go_router/go_router.dart';

import 'pages/billing_home_page.dart';
import 'pages/subscription_plans_page.dart';
import 'pages/subscription_checkout_page.dart';
import 'pages/billing_history_page.dart';

class BillingRoutes {
  BillingRoutes._();

  static const String home = '/billing';
  static const String plans = '/billing/plans';
  static const String checkout = '/billing/checkout';
  static const String history = '/billing/history';

  static List<RouteBase> get routes => [
        GoRoute(
          path: home,
          name: 'billing-home',
          builder: (context, state) => const BillingHomePage(),
        ),
        GoRoute(
          path: plans,
          name: 'billing-plans',
          builder: (context, state) => const SubscriptionPlansPage(),
        ),
        GoRoute(
          path: checkout,
          name: 'billing-checkout',
          builder: (context, state) => const SubscriptionCheckoutPage(),
        ),
        GoRoute(
          path: history,
          name: 'billing-history',
          builder: (context, state) => const BillingHistoryPage(),
        ),
      ];
}
