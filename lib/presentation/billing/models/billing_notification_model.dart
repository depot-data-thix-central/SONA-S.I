// lib/presentation/billing/models/billing_notification_model.dart

import 'billing_models.dart';

enum BillingNotificationType {
  subscriptionActivated,
  subscriptionExpiring,
  subscriptionExpired,
  paymentSuccessful,
  paymentFailed,
  invoiceCreated,
  invoiceOverdue,
  creditAdded,
  creditExpiring,
  planChanged,
  accountSuspended,
  accountReactivated,
}

enum BillingNotificationPriority {
  low,
  normal,
  high,
  urgent,
}

class BillingNotificationModel {
  final String id;
  final String billingAccountId;
  final String? companyId;

  final BillingNotificationType type;
  final BillingNotificationPriority priority;

  final String title;
  final String message;

  final String? referenceType;
  final String? referenceId;

  final bool isRead;
  final DateTime? readAt;

  final DateTime? scheduledAt;
  final DateTime? sentAt;
  final DateTime createdAt;

  final Map<String, dynamic> metadata;

  const BillingNotificationModel({
    required this.id,
    required this.billingAccountId,
    this.companyId,
    required this.type,
    this.priority = BillingNotificationPriority.normal,
    required this.title,
    required this.message,
    this.referenceType,
    this.referenceId,
    this.isRead = false,
    this.readAt,
    this.scheduledAt,
    this.sentAt,
    required this.createdAt,
    this.metadata = const {},
  });

  bool get isUrgent =>
      priority == BillingNotificationPriority.urgent;

  bool get isHighPriority =>
      priority == BillingNotificationPriority.high ||
      priority == BillingNotificationPriority.urgent;

  bool get isScheduled =>
      scheduledAt != null && sentAt == null;

  bool get hasBeenSent => sentAt != null;

  factory BillingNotificationModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingNotificationModel(
      id: BillingModelParser.string(json['id']),
      billingAccountId:
          BillingModelParser.string(json['billing_account_id']),
      companyId: BillingModelParser.nullableString(json['company_id']),
      type: BillingNotificationType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => BillingNotificationType.paymentFailed,
      ),
      priority: BillingNotificationPriority.values.firstWhere(
        (value) => value.name == json['priority'],
        orElse: () => BillingNotificationPriority.normal,
      ),
      title: BillingModelParser.string(json['title']),
      message: BillingModelParser.string(json['message']),
      referenceType:
          BillingModelParser.nullableString(json['reference_type']),
      referenceId:
          BillingModelParser.nullableString(json['reference_id']),
      isRead: BillingModelParser.boolean(
        json['is_read'],
        fallback: false,
      ),
      readAt: BillingModelParser.dateTime(json['read_at']),
      scheduledAt: BillingModelParser.dateTime(json['scheduled_at']),
      sentAt: BillingModelParser.dateTime(json['sent_at']),
      createdAt: BillingModelParser.dateTime(json['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      metadata: BillingModelParser.object(json['metadata']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'company_id': companyId,
      'type': type.name,
      'priority': priority.name,
      'title': title,
      'message': message,
      'reference_type': referenceType,
      'reference_id': referenceId,
      'is_read': isRead,
      'read_at': readAt?.toIso8601String(),
      'scheduled_at': scheduledAt?.toIso8601String(),
      'sent_at': sentAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'metadata': metadata,
    };
  }

  BillingNotificationModel markAsRead({
    DateTime? readDate,
  }) {
    return BillingNotificationModel(
      id: id,
      billingAccountId: billingAccountId,
      companyId: companyId,
      type: type,
      priority: priority,
      title: title,
      message: message,
      referenceType: referenceType,
      referenceId: referenceId,
      isRead: true,
      readAt: readDate ?? DateTime.now(),
      scheduledAt: scheduledAt,
      sentAt: sentAt,
      createdAt: createdAt,
      metadata: metadata,
    );
  }
}

class BillingNotificationSummary {
  final int total;
  final int unread;
  final int urgent;
  final int highPriority;

  const BillingNotificationSummary({
    required this.total,
    required this.unread,
    required this.urgent,
    required this.highPriority,
  });

  factory BillingNotificationSummary.calculate(
    List<BillingNotificationModel> notifications,
  ) {
    return BillingNotificationSummary(
      total: notifications.length,
      unread: notifications.where((item) => !item.isRead).length,
      urgent: notifications
          .where((item) => !item.isRead && item.isUrgent)
          .length,
      highPriority: notifications
          .where((item) => !item.isRead && item.isHighPriority)
          .length,
    );
  }
}
