
// lib/presentation/thix_ia/go_to_market/finance/repositories/gtm_financial_report_repository.dart

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gtm_financial_report_model.dart';

class GtmFinancialReportRepository {
  final SupabaseClient _db;

  GtmFinancialReportRepository(this._db);

  static const String table = 'gtm_financial_reports';

  // ===========================================================================
  // GET REPORTS
  // ===========================================================================

  Future<List<GtmFinancialReportModel>> getReports({
    required String shopId,
    String? reportType,
    String? status,
    String? periodType,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      var query = _db
          .from(table)
          .select()
          .eq('shop_id', shopId);

      if (reportType != null && reportType.isNotEmpty) {
        query = query.eq('report_type', reportType);
      }

      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      }

      if (periodType != null && periodType.isNotEmpty) {
        query = query.eq('period_type', periodType);
      }

      if (startDate != null) {
        query = query.gte(
          'period_end',
          _dateOnly(startDate),
        );
      }

      if (endDate != null) {
        query = query.lte(
          'period_start',
          _dateOnly(endDate),
        );
      }

      final rows = await query
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      return rows
          .map(
            (row) => GtmFinancialReportModel.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les rapports financiers : $e');
    }
  }

  // ===========================================================================
  // GET REPORT BY ID
  // ===========================================================================

  Future<GtmFinancialReportModel?> getReportById({
    required String shopId,
    required String reportId,
  }) async {
    try {
      final row = await _db
          .from(table)
          .select()
          .eq('shop_id', shopId)
          .eq('id', reportId)
          .maybeSingle();

      if (row == null) return null;

      return GtmFinancialReportModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible de charger ce rapport : $e');
    }
  }

  // ===========================================================================
  // CREATE REPORT DEFINITION
  // ===========================================================================

  Future<GtmFinancialReportModel> createReport(
    GtmFinancialReportModel report,
  ) async {
    final errors = report.validate();

    if (errors.isNotEmpty) {
      throw Exception(errors.join('\n'));
    }

    try {
      final row = await _db
          .from(table)
          .insert(report.toInsertJson())
          .select()
          .single();

      return GtmFinancialReportModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible de créer le rapport : $e');
    }
  }

  // ===========================================================================
  // UPDATE REPORT DEFINITION
  // ===========================================================================

  Future<GtmFinancialReportModel> updateReport(
    GtmFinancialReportModel report,
  ) async {
    if (report.id == null || report.id!.isEmpty) {
      throw Exception('Identifiant du rapport manquant.');
    }

    if (report.isGenerated || report.isArchived) {
      throw Exception(
        'Un rapport généré ou archivé ne peut plus être modifié.',
      );
    }

    final errors = report.validate();

    if (errors.isNotEmpty) {
      throw Exception(errors.join('\n'));
    }

    try {
      final row = await _db
          .from(table)
          .update(report.toUpdateJson())
          .eq('id', report.id!)
          .eq('shop_id', report.shopId)
          .eq('status', 'draft')
          .select()
          .single();

      return GtmFinancialReportModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible de modifier le rapport : $e');
    }
  }

  // ===========================================================================
  // ARCHIVE REPORT
  // ===========================================================================

  Future<GtmFinancialReportModel> archiveReport({
    required String shopId,
    required String reportId,
  }) async {
    try {
      final row = await _db
          .from(table)
          .update({'status': 'archived'})
          .eq('shop_id', shopId)
          .eq('id', reportId)
          .eq('status', 'generated')
          .select()
          .single();

      return GtmFinancialReportModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible d’archiver le rapport : $e');
    }
  }

  // ===========================================================================
  // DELETE DRAFT REPORT
  // ===========================================================================

  Future<void> deleteDraftReport({
    required String shopId,
    required String reportId,
  }) async {
    try {
      await _db
          .from(table)
          .delete()
          .eq('shop_id', shopId)
          .eq('id', reportId)
          .eq('status', 'draft');
    } catch (e) {
      throw Exception('Impossible de supprimer le rapport : $e');
    }
  }

  // ===========================================================================
  // GENERATED REPORTS
  // ===========================================================================

  Future<List<GtmFinancialReportModel>> getGeneratedReports({
    required String shopId,
    int limit = 30,
  }) async {
    try {
      final rows = await _db
          .from(table)
          .select()
          .eq('shop_id', shopId)
          .eq('status', 'generated')
          .order('generated_at', ascending: false)
          .limit(limit);

      return rows
          .map(
            (row) => GtmFinancialReportModel.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les rapports générés : $e');
    }
  }

  // ===========================================================================
  // REPORT COUNTS
  // ===========================================================================

  Future<Map<String, int>> getReportCounts({
    required String shopId,
  }) async {
    try {
      final rows = await _db
          .from(table)
          .select('status')
          .eq('shop_id', shopId);

      final result = <String, int>{
        'draft': 0,
        'generated': 0,
        'archived': 0,
        'total': rows.length,
      };

      for (final row in rows) {
        final status = row['status']?.toString();

        if (status != null && result.containsKey(status)) {
          result[status] = result[status]! + 1;
        }
      }

      return result;
    } catch (e) {
      throw Exception('Impossible de compter les rapports : $e');
    }
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  String _dateOnly(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}
