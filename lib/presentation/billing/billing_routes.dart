import 'package:go_router/go_router.dart';

import 'pages/billing_history_page.dart';
import 'pages/billing_home_page.dart';
import 'pages/billing_invoices_page.dart';
import 'pages/invoice_detail_page.dart';
import 'pages/payment_methods_page.dart';
import 'pages/payment_processing_page.dart';
import 'pages/payment_result_page.dart';
import 'pages/subscription_checkout_page.dart';
import 'pages/subscription_management_page.dart';
import 'pages/subscription_plans_page.dart';

class BillingRoutes {
  BillingRoutes._();

  static const String home = '/billing';
  static const String plans = '/billing/plans';
  static const String checkout = '/billing/checkout';
  static const String history = '/billing/history';
  static const String processing = '/billing/processing';
  static const String result = '/billing/result';
  static const String invoices = '/billing/invoices';
  static const String invoiceDetail = '/billing/invoices/detail';
  static const String management = '/billing/management';
  static const String methods = '/billing/methods';

  static String invoiceDetailPath(String id) => '$invoiceDetail?invoice_id=$id';
  static String processingPath(String paymentId, {String? url}) =>
      '$processing?payment_id=$paymentId${url != null ? '&url=${Uri.encodeComponent(url)}' : ''}';
  static String resultPath(String kind, String paymentId, {String? invoiceId}) =>
      '$result?kind=$kind&payment_id=$paymentId${invoiceId != null ? '&invoice_id=$invoiceId' : ''}';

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
          builder: (context, state) {
            final q = state.uri.queryParameters;
            return SubscriptionCheckoutPage(
              planId: q['plan_id'],
              planCode: q['plan_code'],
              priceId: q['price_id'],
              invoiceId: q['invoice_id'],
              billingPeriod: q['period'],
            );
          },
        ),
        GoRoute(
          path: history,
          name: 'billing-history',
          builder: (context, state) => const BillingHistoryPage(),
        ),
        GoRoute(
          path: processing,
          name: 'billing-processing',
          builder: (context, state) {
            final q = state.uri.queryParameters;
            return PaymentProcessingPage(
              paymentId: q['payment_id'] ?? '',
              paymentUrl: q['url'],
            );
          },
        ),
        GoRoute(
          path: result,
          name: 'billing-result',
          builder: (context, state) {
            final q = state.uri.queryParameters;
            return PaymentResultPage(
              kind: PaymentResultKindX.fromString(q['kind'] ?? 'pending'),
              paymentId: q['payment_id'] ?? '',
              invoiceId: q['invoice_id'],
            );
          },
        ),
        GoRoute(
          path: invoices,
          name: 'billing-invoices',
          builder: (context, state) => const BillingInvoicesPage(),
        ),
        GoRoute(
          path: invoiceDetail,
          name: 'billing-invoice-detail',
          builder: (context, state) => InvoiceDetailPage(
            invoiceId: state.uri.queryParameters['invoice_id'] ?? '',
          ),
        ),
        GoRoute(
          path: management,
          name: 'billing-management',
          builder: (context, state) => const SubscriptionManagementPage(),
        ),
        GoRoute(
          path: methods,
          name: 'billing-methods',
          builder: (context, state) => const PaymentMethodsPage(),
        ),
      ];
}
