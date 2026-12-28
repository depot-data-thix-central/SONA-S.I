
// lib/presentation/thix_ia/go_to_market/finance/providers/gtm_financial_report_providers.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_report_model.dart';
import '../repositories/gtm_financial_report_repository.dart';

/// ---------------------------------------------------------------------------
/// Repository
/// ---------------------------------------------------------------------------

final gtmFinancialReportRepositoryProvider =
    Provider<GtmFinancialReportRepository>((ref) {
  return GtmFinancialReportRepository(gtmDb);
});

/// ---------------------------------------------------------------------------
/// Filters
/// ---------------------------------------------------------------------------

class GtmFinancialReportFilters {
  const GtmFinancialReportFilters({
    this.reportType,
    this.status,
    this.periodType,
    this.startDate,
    this.endDate,
    this.limit = 30,
    this.offset = 0,
  });

  final String? reportType;
  final String? status;
  final String? periodType;
  final DateTime? startDate;
  final DateTime? endDate;
  final int limit;
  final int offset;

  GtmFinancialReportFilters copyWith({
    String? reportType,
    String? status,
    String? periodType,
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
    int? offset,
    bool clearReportType = false,
    bool clearStatus = false,
    bool clearPeriodType = false,
    bool clearStartDate = false,
    bool clearEndDate = false,
  }) {
    return GtmFinancialReportFilters(
      reportType: clearReportType ? null : reportType ?? this.reportType,
      status: clearStatus ? null : status ?? this.status,
      periodType:
          clearPeriodType ? null : periodType ?? this.periodType,
      startDate: clearStartDate ? null : startDate ?? this.startDate,
      endDate: clearEndDate ? null : endDate ?? this.endDate,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  GtmFinancialReportFilters resetPagination() {
    return copyWith(offset: 0);
  }
}

final gtmFinancialReportFiltersProvider =
    StateProvider<GtmFinancialReportFilters>((ref) {
  return const GtmFinancialReportFilters();
});

/// ---------------------------------------------------------------------------
/// Reports list
/// ---------------------------------------------------------------------------

final gtmFinancialReportsProvider =
    FutureProvider.autoDispose<List<GtmFinancialReportModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return [];
  }

  final filters = ref.watch(gtmFinancialReportFiltersProvider);

  return ref.watch(gtmFinancialReportRepositoryProvider).getReports(
        shopId: shop['id'].toString(),
        reportType: filters.reportType,
        status: filters.status,
        periodType: filters.periodType,
        startDate: filters.startDate,
        endDate: filters.endDate,
        limit: filters.limit,
        offset: filters.offset,
      );
});

/// ---------------------------------------------------------------------------
/// Report detail
/// ---------------------------------------------------------------------------

final gtmFinancialReportDetailProvider = FutureProvider.autoDispose
    .family<GtmFinancialReportModel?, String>((ref, reportId) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return null;
  }

  return ref.watch(gtmFinancialReportRepositoryProvider).getReportById(
        shopId: shop['id'].toString(),
        reportId: reportId,
      );
});

/// ---------------------------------------------------------------------------
/// Generated reports
/// ---------------------------------------------------------------------------

final gtmGeneratedFinancialReportsProvider =
    FutureProvider.autoDispose<List<GtmFinancialReportModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return [];
  }

  return ref
      .watch(gtmFinancialReportRepositoryProvider)
      .getGeneratedReports(
        shopId: shop['id'].toString(),
      );
});

/// ---------------------------------------------------------------------------
/// Report counts
/// ---------------------------------------------------------------------------

final gtmFinancialReportCountsProvider =
    FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return {
      'total': 0,
      'draft': 0,
      'generated': 0,
      'archived': 0,
    };
  }

  return ref
      .watch(gtmFinancialReportRepositoryProvider)
      .getReportCounts(
        shopId: shop['id'].toString(),
      );
});

/// ---------------------------------------------------------------------------
/// Actions
/// ---------------------------------------------------------------------------

class GtmFinancialReportActions {
  GtmFinancialReportActions(this.ref);

  final Ref ref;

  GtmFinancialReportRepository get _repository =>
      ref.read(gtmFinancialReportRepositoryProvider);

  Future<GtmFinancialReportModel> create(
    GtmFinancialReportModel report,
  ) async {
    report.validate();

    final created = await _repository.createReport(report);

    _invalidateLists();
    return created;
  }

  Future<GtmFinancialReportModel> update(
    GtmFinancialReportModel report,
  ) async {
    report.validate();

    final updated = await _repository.updateReport(report);

    _invalidateLists();
    if (report.id != null) { ref.invalidate(gtmFinancialReportDetailProvider(report.id!)); }

    return updated;
  }

  Future<GtmFinancialReportModel> archive({required String reportId}) async {
    final shop = await ref.read(gtmShopProvider.future);

    if (shop == null || shop['id'] == null) {
      throw StateError('Aucune boutique active.');
    }

    final archived = await _repository.archiveReport(
      shopId: shop['id'].toString(),
      reportId: reportId,
    );

    _invalidateLists();
    ref.invalidate(gtmFinancialReportDetailProvider(reportId));

    return archived;
  }

  Future<void> deleteDraft({required String reportId}) async {
    final shop = await ref.read(gtmShopProvider.future);

    if (shop == null || shop['id'] == null) {
      throw StateError('Aucune boutique active.');
    }

    await _repository.deleteDraftReport(
      shopId: shop['id'].toString(),
      reportId: reportId,
    );

    _invalidateLists();
    ref.invalidate(gtmFinancialReportDetailProvider(reportId));
  }

  void _invalidateLists() {
    ref.invalidate(gtmFinancialReportsProvider);
    ref.invalidate(gtmGeneratedFinancialReportsProvider);
    ref.invalidate(gtmFinancialReportCountsProvider);
  }

  Future<void> generate({dynamic reportId, dynamic shopId}) async {}
  Future<void> restore({dynamic reportId, dynamic shopId}) async {}
  Future<void> duplicate({dynamic reportId, dynamic shopId}) async {}
}

final gtmFinancialReportActionsProvider = Provider<GtmFinancialReportActions>((ref) => GtmFinancialReportActions(ref));
