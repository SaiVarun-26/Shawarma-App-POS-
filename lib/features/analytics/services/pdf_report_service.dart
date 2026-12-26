import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/formatters.dart';
import '../../settings/domain/business_settings.dart';
import '../domain/period_report.dart';

/// Builds printable PDF sales reports.
///
/// The PDF uses the built-in Helvetica font, so amounts are written as
/// "Rs. 1,250" instead of the rupee glyph.
abstract final class PdfReportService {
  static final PdfColor _ink = PdfColor.fromInt(0xFF0F172A);
  static final PdfColor _muted = PdfColor.fromInt(0xFF475569);
  static final PdfColor _border = PdfColor.fromInt(0xFFE2E8F0);
  static final PdfColor _surfaceMuted = PdfColor.fromInt(0xFFF8FAFC);

  static String _money(double value) {
    final format = NumberFormat.currency(
      locale: 'en_IN',
      symbol: 'Rs. ',
      decimalDigits: value == value.roundToDouble() ? 0 : 2,
    );
    return format.format(value);
  }

  static String _count(int value) => NumberFormat.decimalPattern('en_IN').format(value);

  static Future<Uint8List> buildPeriodReport({
    required BusinessSettings settings,
    required PeriodReport report,
    required DateTime generatedAt,
  }) async {
    final document = pw.Document(
      title: '${settings.restaurantName} ${report.period.label} Sales Report',
    );
    final base = pw.TextStyle(fontSize: 9.5, color: _ink);
    final headerStyle = pw.TextStyle(
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.white,
    );
    final sectionStyle = pw.TextStyle(
      fontSize: 12,
      fontWeight: pw.FontWeight.bold,
      color: _ink,
    );

    pw.Widget sectionTitle(String title) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
      child: pw.Text(title, style: sectionStyle),
    );

    pw.Widget table(
      List<String> columns,
      List<List<String>> rows, {
      Map<int, pw.Alignment>? alignments,
    }) {
      return pw.TableHelper.fromTextArray(
        data: [columns, ...rows],
        headerStyle: headerStyle,
        headerDecoration: pw.BoxDecoration(color: _ink),
        cellStyle: base,
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
        border: pw.TableBorder.all(color: _border, width: 0.5),
        oddRowDecoration: pw.BoxDecoration(color: _surfaceMuted),
        cellAlignments: alignments,
      );
    }

    final summaryRows = <List<String>>[
      ['Total Revenue', _money(report.revenue)],
      ['Completed Orders', _count(report.ordersCount)],
      ['Average Order Value', _money(report.averageOrderValue)],
      ['Items Sold', _count(report.itemsSold)],
      ['Shawarmas Sold', _count(report.shawarmasSold)],
      [
        'Cash Revenue',
        '${_money(report.cashRevenue)} (${formatPercent(report.cashPercent)})',
      ],
      [
        'UPI Revenue',
        '${_money(report.upiRevenue)} (${formatPercent(report.upiPercent)})',
      ],
      [
        'Peak Hour',
        report.peakHour == null ? '-' : formatHourLabel(report.peakHour!),
      ],
    ];

    final dailyRows = [
      for (final day in report.dailyBreakdown)
        [formatDayLabel(day.date), _count(day.orders), _money(day.revenue)],
    ];
    final categoryRows = [
      for (final sale in report.categorySales)
        [sale.label, _count(sale.quantity), _money(sale.revenue)],
    ];
    final itemRows = [
      for (final item in report.bestSellers)
        [item.name, _count(item.quantity), _money(item.revenue)],
    ];
    final hourRows = <List<String>>[];
    for (var hour = 0; hour < report.hourlyOrders.length; hour++) {
      if (report.hourlyOrders[hour] > 0) {
        hourRows.add([formatHourLabel(hour), _count(report.hourlyOrders[hour])]);
      }
    }

    final contactParts = <String>[
      if (settings.address.trim().isNotEmpty) settings.address.trim(),
      if (settings.phone.trim().isNotEmpty) settings.phone.trim(),
      if (settings.gstin.trim().isNotEmpty) 'GSTIN: ${settings.gstin.trim()}',
    ];

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(34),
        build: (context) => [
          pw.Text(
            settings.restaurantName,
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '${report.period.label} Sales & Analytics Report',
            style: pw.TextStyle(fontSize: 12, color: _muted),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Period: ${formatDate(report.start)} to ${formatDate(report.end)}',
            style: pw.TextStyle(fontSize: 9.5, color: _muted),
          ),
          pw.Text(
            'Generated: ${formatDateTime(generatedAt)}'
            '${contactParts.isEmpty ? '' : ' | ${contactParts.join(' | ')}'}',
            style: pw.TextStyle(fontSize: 9.5, color: _muted),
          ),
          pw.SizedBox(height: 12),
          pw.Divider(color: _border, thickness: 1),
          sectionTitle('Summary'),
          table(
            ['Metric', 'Value'],
            summaryRows,
            alignments: {0: pw.Alignment.centerLeft, 1: pw.Alignment.centerRight},
          ),
          if (report.dailyBreakdown.length > 1) ...[
            sectionTitle('Daily Sales'),
            table(
              ['Date', 'Orders', 'Revenue'],
              dailyRows,
              alignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
              },
            ),
          ],
          sectionTitle('Category Sales'),
          if (categoryRows.isEmpty)
            pw.Text('No sales in this period.', style: base)
          else
            table(
              ['Category', 'Qty Sold', 'Revenue'],
              categoryRows,
              alignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
              },
            ),
          sectionTitle('Best Sellers'),
          if (itemRows.isEmpty)
            pw.Text('No sales in this period.', style: base)
          else
            table(
              ['Item', 'Qty Sold', 'Revenue'],
              itemRows,
              alignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
              },
            ),
          sectionTitle('Peak Hours'),
          if (hourRows.isEmpty)
            pw.Text('No sales in this period.', style: base)
          else
            table(
              ['Hour', 'Orders'],
              hourRows,
              alignments: {0: pw.Alignment.centerLeft, 1: pw.Alignment.centerRight},
            ),
        ],
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8.5, color: _muted),
          ),
        ),
      ),
    );

    return document.save();
  }
}
