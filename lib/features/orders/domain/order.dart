import '../../auth/domain/app_user.dart' show parseDate;
import '../../menu/domain/menu_item.dart';

/// Kitchen and cashier lifecycle of an order.
///
/// newOrder -> inProgress -> ready -> collected
/// "Collected" is also the archive step: analytics count an order only after
/// the cashier marks it collected.
enum OrderStatus {
  newOrder,
  inProgress,
  ready,
  collected;

  String get label => switch (this) {
    OrderStatus.newOrder => 'New',
    OrderStatus.inProgress => 'In Progress',
    OrderStatus.ready => 'Ready',
    OrderStatus.collected => 'Collected',
  };

  bool get isActive => this != OrderStatus.collected;

  static OrderStatus fromName(Object? value) {
    return OrderStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => OrderStatus.newOrder,
    );
  }
}

enum PaymentMethod {
  cash,
  upi;

  String get label => switch (this) {
    PaymentMethod.cash => 'Cash',
    PaymentMethod.upi => 'UPI',
  };

  static PaymentMethod fromName(Object? value) {
    final normalized = value?.toString().trim().toLowerCase();
    return normalized == 'upi' ? PaymentMethod.upi : PaymentMethod.cash;
  }
}

abstract final class OrderSources {
  static const pos = 'pos';
  static const import = 'import';
}

class OrderItem {
  const OrderItem({
    required this.menuItemId,
    required this.name,
    required this.category,
    required this.variantLabel,
    required this.unitPrice,
    required this.quantity,
    this.note,
  });

  final String menuItemId;
  final String name;

  /// Menu category name at the time of the order (for example "Rolls").
  final String? category;
  final String variantLabel;
  final double unitPrice;
  final int quantity;
  final String? note;

  double get lineTotal => unitPrice * quantity;

  Map<String, dynamic> toJson() => {
    'menuItemId': menuItemId,
    'name': name,
    'category': category,
    'variantLabel': variantLabel,
    'unitPrice': unitPrice,
    'quantity': quantity,
    'note': note,
  };

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      menuItemId: json['menuItemId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: categoryFromKey(json['category']),
      variantLabel: json['variantLabel'] as String? ?? '',
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      note: (json['note'] as String?)?.trim().isEmpty ?? true
          ? null
          : json['note'] as String?,
    );
  }
}

class Order {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.shiftId,
    required this.createdAt,
    required this.items,
    required this.paymentMethod,
    required this.status,
    this.notes = '',
    this.createdBy,
    this.createdByName,
    this.source = OrderSources.pos,
    this.acceptedAt,
    this.readyAt,
    this.collectedAt,
    required this.subtotal,
    required this.total,
  });

  final String id;

  /// Sequential number inside the shift. Zero for imported sales.
  final int orderNumber;
  final String shiftId;
  final DateTime createdAt;
  final List<OrderItem> items;
  final PaymentMethod paymentMethod;
  final OrderStatus status;
  final String notes;
  final String? createdBy;
  final String? createdByName;

  /// [OrderSources.pos] or [OrderSources.import].
  final String source;
  final DateTime? acceptedAt;
  final DateTime? readyAt;
  final DateTime? collectedAt;
  final double subtotal;
  final double total;

  bool get isImport => source == OrderSources.import;

  String get displayNumber => isImport ? 'IMP' : '#$orderNumber';

  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);

  /// Time used for business reports and peak-hour grouping.
  DateTime get businessTime => collectedAt ?? createdAt;

  Order copyWith({
    OrderStatus? status,
    DateTime? acceptedAt,
    DateTime? readyAt,
    DateTime? collectedAt,
  }) {
    return Order(
      id: id,
      orderNumber: orderNumber,
      shiftId: shiftId,
      createdAt: createdAt,
      items: items,
      paymentMethod: paymentMethod,
      status: status ?? this.status,
      notes: notes,
      createdBy: createdBy,
      createdByName: createdByName,
      source: source,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      readyAt: readyAt ?? this.readyAt,
      collectedAt: collectedAt ?? this.collectedAt,
      subtotal: subtotal,
      total: total,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'orderNumber': orderNumber,
    'shiftId': shiftId,
    'createdAt': createdAt.toIso8601String(),
    'items': items.map((item) => item.toJson()).toList(),
    'paymentMethod': paymentMethod.name,
    'status': status.name,
    'notes': notes,
    'createdBy': createdBy,
    'createdByName': createdByName,
    'source': source,
    'acceptedAt': acceptedAt?.toIso8601String(),
    'readyAt': readyAt?.toIso8601String(),
    'collectedAt': collectedAt?.toIso8601String(),
    'subtotal': subtotal,
    'total': total,
  };

  factory Order.fromJson(Map<String, dynamic> json, {String? id}) {
    final rawItems = json['items'];
    final items = <OrderItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map) {
          items.add(OrderItem.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return Order(
      id: id ?? (json['id'] as String? ?? ''),
      orderNumber: (json['orderNumber'] as num?)?.toInt() ?? 0,
      shiftId: json['shiftId'] as String? ?? '',
      createdAt: parseDate(json['createdAt']) ?? DateTime.now(),
      items: items,
      paymentMethod: PaymentMethod.fromName(json['paymentMethod']),
      status: OrderStatus.fromName(json['status']),
      notes: json['notes'] as String? ?? '',
      createdBy: json['createdBy'] as String?,
      createdByName: json['createdByName'] as String?,
      source: json['source'] as String? ?? OrderSources.pos,
      acceptedAt: parseDate(json['acceptedAt']),
      readyAt: parseDate(json['readyAt']),
      collectedAt: parseDate(json['collectedAt']),
      subtotal: (json['subtotal'] as num?)?.toDouble() ??
          items.fold(0, (sum, item) => sum + item.lineTotal),
      total: (json['total'] as num?)?.toDouble() ??
          items.fold(0, (sum, item) => sum + item.lineTotal),
    );
  }
}

/// Input for creating an order. The repository assigns the final order number.
class OrderDraft {
  const OrderDraft({
    required this.shiftId,
    required this.baseSequence,
    required this.items,
    required this.paymentMethod,
    this.notes = '',
    required this.createdBy,
    required this.createdByName,
    this.source = OrderSources.pos,
    this.importedAt,
    this.importedTotal,
  });

  final String shiftId;

  /// Last order sequence the caller knows for the shift.
  final int baseSequence;
  final List<OrderItem> items;
  final PaymentMethod paymentMethod;
  final String notes;
  final String createdBy;
  final String createdByName;
  final String source;

  /// Timestamp of an imported sale. Null for POS orders.
  final DateTime? importedAt;

  /// Declared total of an imported sale when it differs from line sums.
  final double? importedTotal;

  bool get isImport => source == OrderSources.import;

  double get itemsTotal => items.fold(0, (sum, item) => sum + item.lineTotal);
}
