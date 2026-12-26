import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../analytics/domain/period_report.dart';
import '../../analytics/services/pdf_report_service.dart';
import '../../analytics/services/sales_import_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../menu/presentation/menu_providers.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/order_providers.dart';
import '../../shift/presentation/shift_providers.dart';
import '../../staff/presentation/staff_providers.dart';
import 'widgets/charts.dart';
import 'widgets/kpi_card.dart';

/// Owner reports: daily, weekly and monthly sales with PDF export, sales
/// import (CSV, Excel, JSON) and JSON backup export.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.daily;
  bool _exporting = false;
  bool _importing = false;

  Future<void> _exportPdf(PeriodReport report) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final settings = ref.read(businessSettingsValueProvider);
      final cleanName = settings.restaurantName
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final fileName =
          '${cleanName.isEmpty ? 'restaurant' : cleanName}_${report.period.label.toLowerCase()}_report.pdf';
      final bytes = await PdfReportService.buildPeriodReport(
        settings: settings,
        report: report,
        generatedAt: DateTime.now(),
      );
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: fileName,
        format: PdfPageFormat.a4,
      );
    } catch (error) {
      if (mounted) {
        showAppSnack(
          context,
          'Could not create the PDF. ${describeError(error)}',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _importFile() async {
    if (_importing) return;
    final shift = ref.read(activeShiftProvider).value;
    final owner = ref.read(currentUserProvider).value;
    if (shift == null || owner == null) {
      showAppSnack(
        context,
        'Open the shop first. Imported sales are added to the current shift.',
        isError: true,
      );
      return;
    }
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choose a sales file',
        type: FileType.custom,
        allowedExtensions: const ['csv', 'xlsx', 'xls', 'json'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _importing = true);
      final imported = SalesImportService.parseFile(
        fileName: file.name,
        bytes: bytes,
      );
      final drafts = <OrderDraft>[
        for (final sale in imported)
          OrderDraft(
            shiftId: shift.id,
            baseSequence: 0,
            items: [for (final line in sale.lines) line.toOrderItem()],
            paymentMethod: sale.paymentMethod,
            notes: sale.reference == null
                ? 'Imported sale'
                : 'Imported sale · ${sale.reference}',
            createdBy: owner.uid,
            createdByName: owner.name,
            source: OrderSources.import,
            importedAt: sale.timestamp,
            importedTotal: sale.declaredTotal,
          ),
      ];
      final count = await ref.read(orderRepositoryProvider).importOrders(drafts);
      final total = drafts.fold<double>(
        0,
        (sum, draft) => sum + (draft.importedTotal ?? draft.itemsTotal),
      );
      if (mounted) {
        showAppSnack(
          context,
          'Imported $count ${count == 1 ? 'sale' : 'sales'} (${formatMoney(total)}) into the current shift.',
        );
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(context, describeError(error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _downloadTemplate() async {
    try {
      final bytes = Uint8List.fromList(
        utf8.encode(SalesImportService.csvTemplate()),
      );
      final result = await FilePicker.saveFile(
        fileName: 'shawarma_sales_import_template.csv',
        bytes: bytes,
        mimeType: 'text/csv',
      );
      if (mounted && (result != null || kIsWeb)) {
        showAppSnack(context, 'CSV import template saved.');
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(
          context,
          'Could not save the template. ${describeError(error)}',
          isError: true,
        );
      }
    }
  }

  Future<void> _exportBackup() async {
    try {
      final settings = ref.read(businessSettingsValueProvider);
      final menu = ref.read(menuProvider).value ?? const [];
      final staff = ref.read(staffProvider).value ?? const [];
      final shifts = ref.read(recentShiftsProvider).value ?? const [];
      final orders = ref.read(recentOrdersProvider).value ?? const <Order>[];
      final payload = <String, dynamic>{
        'format': 'shawarma-pos-backup',
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'settings': settings.toJson(),
        'menu': [for (final item in menu) item.toJson()],
        'staff': [
          for (final member in staff) {...member.toJson(), 'password': null},
        ],
        'shifts': [for (final shift in shifts) shift.toJson()],
        'orders': [for (final order in orders) order.toJson()],
      };
      final text = const JsonEncoder.withIndent('  ').convert(payload);
      final bytes = Uint8List.fromList(utf8.encode(text));
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final result = await FilePicker.saveFile(
        fileName: 'shawarma_pos_backup_$stamp.json',
        bytes: bytes,
        mimeType: 'application/json',
      );
      if (mounted && (result != null || kIsWeb)) {
        showAppSnack(context, 'JSON backup exported.');
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(
          context,
          'Could not export the backup. ${describeError(error)}',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(recentOrdersProvider).value ?? const <Order>[];
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final report = PeriodReportCalculator.compute(
      orders: orders,
      period: _period,
      now: now,
    );
    final shift = ref.watch(activeShiftProvider).value;

    final topItemQuantity = report.bestSellers.isEmpty
        ? 1
        : report.bestSellers.first.quantity;
    final topCategoryRevenue = report.categorySales.isEmpty
        ? 0.0
        : report.categorySales
              .map((sale) => sale.revenue)
              .reduce((a, b) => a > b ? a : b);

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 900;
        final categoryPanel = _panel(
          title: 'Category sales',
          child: report.categorySales.isEmpty
              ? const _MutedText('No sales in this period.')
              : RankedBarList(
                  color: AppColors.ink,
                  items: [
                    for (final sale in report.categorySales)
                      RankedBar(
                        label: sale.label,
                        fraction: topCategoryRevenue <= 0
                            ? 0
                            : sale.revenue / topCategoryRevenue,
                        trailing:
                            '${sale.quantity} sold · ${formatMoney(sale.revenue)}',
                      ),
                  ],
                ),
        );
        final bestSellerPanel = _panel(
          title: 'Best sellers',
          child: report.bestSellers.isEmpty
              ? const _MutedText('No sales in this period.')
              : RankedBarList(
                  items: [
                    for (final item in report.bestSellers)
                      RankedBar(
                        label: item.name,
                        fraction: item.quantity / topItemQuantity,
                        trailing:
                            '${item.quantity} sold · ${formatMoney(item.revenue)}',
                      ),
                  ],
                ),
        );

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text('Reports', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 2),
            Text(
              'Daily, weekly and monthly sales and analytics. Export a PDF or import past sales.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<ReportPeriod>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ReportPeriod.daily,
                            label: Text('Daily'),
                          ),
                          ButtonSegment(
                            value: ReportPeriod.weekly,
                            label: Text('Weekly'),
                          ),
                          ButtonSegment(
                            value: ReportPeriod.monthly,
                            label: Text('Monthly'),
                          ),
                        ],
                        selected: {_period},
                        onSelectionChanged: (selection) {
                          if (selection.isNotEmpty) {
                            setState(() => _period = selection.first);
                          }
                        },
                      ),
                      AppButton(
                        label: 'Generate PDF report',
                        icon: Icons.picture_as_pdf_outlined,
                        height: 44,
                        isLoading: _exporting,
                        onPressed: () => _exportPdf(report),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${report.period.label} report · ${formatDate(report.start)} to ${formatDate(report.end)}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Collected orders only. Imported sales count as collected.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  KpiGrid(
                    minTileWidth: 180,
                    children: [
                      KpiCard(
                        label: 'Revenue',
                        value: formatMoney(report.revenue),
                        icon: Icons.currency_rupee,
                      ),
                      KpiCard(
                        label: 'Completed orders',
                        value: '${report.ordersCount}',
                        icon: Icons.receipt_long_outlined,
                      ),
                      KpiCard(
                        label: 'Average order value',
                        value: formatMoney(report.averageOrderValue),
                        icon: Icons.calculate_outlined,
                      ),
                      KpiCard(
                        label: 'Items sold',
                        value: '${report.itemsSold}',
                        icon: Icons.shopping_bag_outlined,
                      ),
                      KpiCard(
                        label: 'Shawarmas sold',
                        value: '${report.shawarmasSold}',
                        icon: Icons.lunch_dining_outlined,
                      ),
                      KpiCard(
                        label: 'Peak hour',
                        value: report.peakHour == null
                            ? '–'
                            : formatHourLabel(report.peakHour!),
                        icon: Icons.schedule_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PaymentSplitBar(
                    cash: report.cashRevenue,
                    upi: report.upiRevenue,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (twoColumns)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: categoryPanel),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: bestSellerPanel),
                      ],
                    )
                  else ...[
                    categoryPanel,
                    const SizedBox(height: AppSpacing.md),
                    bestSellerPanel,
                  ],
                  if (report.dailyBreakdown.length > 1) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Daily sales',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final day in report.dailyBreakdown.reversed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 90,
                              child: Text(
                                formatDayLabel(day.date),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '${day.orders} ${day.orders == 1 ? 'order' : 'orders'}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ),
                            Text(
                              formatMoney(day.revenue),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: 'Import sales'),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Import CSV, Excel (.xlsx) or a JSON backup. Imported sales join the current shift as collected orders and count in analytics immediately. PDF files are not supported.',
                    style: TextStyle(fontSize: 13, color: AppColors.inkMuted, height: 1.4),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (shift == null) ...[
                    const NoticeBox(
                      icon: Icons.info_outline,
                      message:
                          'The shop is closed. Open the shop before importing sales.',
                      foreground: AppColors.amber,
                      background: AppColors.amberSoft,
                      border: Color(0xFFFDE68A),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  const NoticeBox(
                    icon: Icons.table_chart_outlined,
                    message:
                        'Columns: date, order_ref, item, category, variant, quantity, unit_price, total, payment_method, note. '
                        'Only "item" is required. Rows with the same order_ref become one sale.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      AppButton(
                        label: 'Import file',
                        icon: Icons.upload_file_outlined,
                        height: 44,
                        isLoading: _importing,
                        onPressed: _importFile,
                      ),
                      AppButton(
                        label: 'CSV template',
                        icon: Icons.download_outlined,
                        tone: AppButtonTone.secondary,
                        height: 44,
                        onPressed: _downloadTemplate,
                      ),
                      AppButton(
                        label: 'Export JSON backup',
                        icon: Icons.archive_outlined,
                        tone: AppButtonTone.secondary,
                        height: 44,
                        onPressed: _exportBackup,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        );
      },
    );
  }

  Widget _panel({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

class _MutedText extends StatelessWidget {
  const _MutedText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
    );
  }
}
