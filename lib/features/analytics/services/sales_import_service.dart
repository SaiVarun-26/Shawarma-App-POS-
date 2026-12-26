import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/app_failure.dart';
import '../../menu/domain/menu_item.dart';
import '../../orders/domain/order.dart';

class ImportedLine {
  const ImportedLine({
    required this.name,
    required this.category,
    required this.variantLabel,
    required this.quantity,
    required this.unitPrice,
    this.note,
  });

  final String name;
  final MenuCategory? category;
  final String variantLabel;
  final int quantity;
  final double unitPrice;
  final String? note;

  OrderItem toOrderItem() {
    return OrderItem(
      menuItemId: '',
      name: name,
      category: category,
      variantLabel: variantLabel,
      unitPrice: unitPrice,
      quantity: quantity,
      note: note,
    );
  }
}

/// One imported sale. Rows that share an order reference become one sale.
class ImportedOrder {
  const ImportedOrder({
    required this.timestamp,
    required this.lines,
    required this.paymentMethod,
    this.declaredTotal,
    this.reference,
  });

  final DateTime timestamp;
  final List<ImportedLine> lines;
  final PaymentMethod paymentMethod;
  final double? declaredTotal;
  final String? reference;
}

/// Reads sales from CSV, Excel (.xlsx) and JSON.
///
/// Accepted columns (header row, case-insensitive):
/// date, order_ref, item, category, variant, quantity, unit_price, total,
/// payment_method, note. Only "item" is required; quantity defaults to 1,
/// unit_price defaults to total / quantity, payment_method defaults to Cash
/// and date defaults to now.
abstract final class SalesImportService {
  static const List<String> templateColumns = [
    'date',
    'order_ref',
    'item',
    'category',
    'variant',
    'quantity',
    'unit_price',
    'total',
    'payment_method',
    'note',
  ];

  static String csvTemplate() {
    final rows = <List<String>>[
      templateColumns,
      [
        '2026-12-26 13:05',
        'A-1001',
        'Chicken Shawarma Roll',
        'Rolls',
        'Regular',
        '2',
        '129',
        '258',
        'UPI',
        'No onion',
      ],
      [
        '2026-12-26 13:05',
        'A-1001',
        'French Fries',
        'Quick Bites',
        'Regular',
        '1',
        '89',
        '89',
        'UPI',
        '',
      ],
    ];
    return Csv(lineDelimiter: '\r\n').encode(rows);
  }

  static List<ImportedOrder> parseFile({
    required String fileName,
    required Uint8List bytes,
  }) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.csv')) {
      return parseCsv(utf8.decode(bytes, allowMalformed: true));
    }
    if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
      return parseExcel(bytes);
    }
    if (lower.endsWith('.json')) {
      return parseJson(utf8.decode(bytes, allowMalformed: true));
    }
    throw const AppFailure(
      'Unsupported file. Use CSV, Excel (.xlsx) or a JSON backup. PDF import is not supported.',
    );
  }

  static List<ImportedOrder> parseCsv(String text) {
    final clean = text.startsWith('\uFEFF') ? text.substring(1) : text;
    if (clean.trim().isEmpty) throw const AppFailure('The file is empty.');
    final decoded = Csv().decode(clean);
    final table = decoded
        .map((row) => row.map<Object?>((cell) => cell).toList())
        .toList();
    return _parseTable(table);
  }

  static List<ImportedOrder> parseExcel(Uint8List bytes) {
    final Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (_) {
      throw const AppFailure('Could not read the Excel file.');
    }
    if (excel.tables.isEmpty) {
      throw const AppFailure('The Excel file has no sheets.');
    }
    final sheet = excel.tables.values.first;
    final table = <List<Object?>>[];
    for (final row in sheet.rows) {
      table.add(row.map(_excelCellText).toList());
    }
    return _parseTable(table);
  }

  static List<ImportedOrder> parseJson(String text) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      throw const AppFailure('The JSON file is not valid.');
    }
    if (decoded is Map && decoded['orders'] is List) {
      return _parseBackup(Map<String, dynamic>.from(decoded));
    }
    if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
      final records = decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final headers = <String>[];
      for (final record in records) {
        for (final key in record.keys) {
          if (!headers.contains(key)) headers.add(key);
        }
      }
      final table = <List<Object?>>[
        headers,
        for (final record in records) [for (final key in headers) record[key]],
      ];
      return _parseTable(table);
    }
    throw const AppFailure(
      'The JSON file must be a list of sales or a JSON backup with "orders".',
    );
  }

  static List<ImportedOrder> _parseBackup(Map<String, dynamic> root) {
    final rawOrders = root['orders'] as List;
    final result = <ImportedOrder>[];
    for (final raw in rawOrders) {
      if (raw is! Map) continue;
      final order = Order.fromJson(Map<String, dynamic>.from(raw));
      if (order.items.isEmpty) continue;
      result.add(
        ImportedOrder(
          timestamp: order.collectedAt ?? order.createdAt,
          lines: [
            for (final item in order.items)
              ImportedLine(
                name: item.name,
                category: item.category,
                variantLabel: item.variantLabel,
                quantity: item.quantity,
                unitPrice: item.unitPrice,
                note: item.note,
              ),
          ],
          paymentMethod: order.paymentMethod,
          declaredTotal: order.total,
          reference: order.isImport ? null : order.displayNumber,
        ),
      );
    }
    if (result.isEmpty) {
      throw const AppFailure('The backup has no sales to import.');
    }
    return result;
  }

  static String _excelCellText(Data? cell) {
    final value = cell?.value;
    return switch (value) {
      null => '',
      TextCellValue() => value.value.text ?? '',
      IntCellValue() => value.value.toString(),
      DoubleCellValue() => value.value.toString(),
      BoolCellValue() => value.value.toString(),
      DateCellValue() => value.asDateTimeLocal().toIso8601String(),
      DateTimeCellValue() => DateTime(
        value.year,
        value.month,
        value.day,
        value.hour,
        value.minute,
        value.second,
      ).toIso8601String(),
      TimeCellValue() =>
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
      FormulaCellValue() => value.formula,
    };
  }

  static List<ImportedOrder> _parseTable(List<List<Object?>> table) {
    // Drop empty rows and columns added by spreadsheet tools.
    final rows = table
        .map(
          (row) => row
              .map((cell) => cell?.toString().trim() ?? '')
              .toList(),
        )
        .where((row) => row.any((cell) => cell.isNotEmpty))
        .toList();
    if (rows.length < 2) {
      throw const AppFailure(
        'The file needs a header row and at least one sale row.',
      );
    }
    final headers = rows.first.map(_normalize).toList();
    int? column(List<String> names) {
      for (final name in names) {
        final index = headers.indexOf(name);
        if (index != -1) return index;
      }
      return null;
    }

    final itemCol = column(['item', 'itemname', 'product', 'productname', 'name']);
    final qtyCol = column(['quantity', 'qty', 'count']);
    final priceCol = column(['unitprice', 'price', 'rate']);
    final totalCol = column(['total', 'amount', 'linetotal']);
    final dateCol = column(['date', 'timestamp', 'datetime', 'dateandtime']);
    final paymentCol = column(['paymentmethod', 'payment', 'paymenttype', 'mode']);
    final categoryCol = column(['category', 'categoryname']);
    final variantCol = column(['variant', 'size', 'portion']);
    final noteCol = column(['note', 'notes', 'customization']);
    final refCol = column(['orderref', 'orderid', 'billno', 'invoiceno', 'bill', 'invoice']);
    if (itemCol == null) {
      throw const AppFailure(
        'Missing "item" column. Expected headers: date, order_ref, item, category, variant, quantity, unit_price, total, payment_method, note.',
      );
    }

    String cell(List<String> row, int? index) =>
        index == null || index >= row.length ? '' : row[index];

    final groups = <String, List<ImportedLine>>{};
    final groupMeta = <String, _GroupMeta>{};
    final orderKeys = <String>[];

    for (var r = 1; r < rows.length; r++) {
      final row = rows[r];
      final name = cell(row, itemCol);
      if (name.isEmpty) continue;
      final quantity = _parseInt(cell(row, qtyCol), fallback: 1);
      if (quantity <= 0) continue;
      final declaredTotal = _parseDouble(cell(row, totalCol));
      final unitPrice =
          _parseDouble(cell(row, priceCol)) ??
          (declaredTotal == null ? 0 : declaredTotal / quantity);
      final reference = cell(row, refCol);
      final key = reference.isNotEmpty ? 'ref:$reference' : 'row:$r';
      final line = ImportedLine(
        name: name,
        category: menuCategoryFromKey(cell(row, categoryCol)),
        variantLabel: cell(row, variantCol).isEmpty ? 'Regular' : cell(row, variantCol),
        quantity: quantity,
        unitPrice: unitPrice,
        note: cell(row, noteCol).isEmpty ? null : cell(row, noteCol),
      );
      if (!groups.containsKey(key)) {
        groups[key] = [];
        orderKeys.add(key);
        groupMeta[key] = _GroupMeta(
          timestamp:
              _parseDate(cell(row, dateCol)) ?? _parseDate(cell(row, 0)) ?? DateTime.now(),
          paymentMethod: PaymentMethod.fromName(cell(row, paymentCol)),
          reference: reference.isEmpty ? null : reference,
        );
      }
      groups[key]!.add(line);
      final total = declaredTotal;
      if (total != null) {
        groupMeta[key]!.declaredTotal = (groupMeta[key]!.declaredTotal ?? 0) + total;
      }
    }

    if (orderKeys.isEmpty) {
      throw const AppFailure('No valid sales rows were found in the file.');
    }

    return [
      for (final key in orderKeys)
        ImportedOrder(
          timestamp: groupMeta[key]!.timestamp,
          lines: groups[key]!,
          paymentMethod: groupMeta[key]!.paymentMethod,
          declaredTotal: groupMeta[key]!.declaredTotal,
          reference: groupMeta[key]!.reference,
        ),
    ];
  }

  static String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static int _parseInt(String value, {int fallback = 0}) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9\-]'), '');
    return int.tryParse(cleaned) ?? fallback;
  }

  static double? _parseDouble(String value) {
    if (value.trim().isEmpty) return null;
    final cleaned = value
        .replaceAll('₹', '')
        .replaceAll('Rs.', '')
        .replaceAll('Rs', '')
        .replaceAll(',', '')
        .replaceAll(' ', '');
    return double.tryParse(cleaned);
  }

  static DateTime? _parseDate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return iso;
    final formats = [
      DateFormat('dd/MM/yyyy HH:mm'),
      DateFormat('dd-MM-yyyy HH:mm'),
      DateFormat('dd/MM/yyyy'),
      DateFormat('dd-MM-yyyy'),
      DateFormat('dd MMM yyyy HH:mm'),
      DateFormat('dd MMM yyyy'),
      DateFormat('MM/dd/yyyy HH:mm'),
      DateFormat('MM/dd/yyyy'),
      DateFormat('dd/MM/yy HH:mm'),
      DateFormat('dd-MM-yy HH:mm'),
    ];
    for (final format in formats) {
      try {
        return format.parseStrict(trimmed);
      } catch (_) {
        // Try the next format.
      }
    }
    return null;
  }
}

class _GroupMeta {
  _GroupMeta({
    required this.timestamp,
    required this.paymentMethod,
    required this.reference,
  });

  final DateTime timestamp;
  final PaymentMethod paymentMethod;
  final String? reference;
  double? declaredTotal;
}
