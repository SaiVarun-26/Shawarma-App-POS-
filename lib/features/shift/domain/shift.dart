import '../../auth/domain/app_user.dart' show parseDate;

enum ShiftStatus {
  open,
  closed;

  static ShiftStatus fromName(Object? value) =>
      value == 'closed' ? ShiftStatus.closed : ShiftStatus.open;
}

/// Snapshot written when the Owner closes a shift.
class ShiftCloseSummary {
  const ShiftCloseSummary({
    required this.totalRevenue,
    required this.totalOrders,
    required this.completedOrders,
  });

  final double totalRevenue;
  final int totalOrders;
  final int completedOrders;

  Map<String, dynamic> toJson() => {
    'totalRevenue': totalRevenue,
    'totalOrders': totalOrders,
    'completedOrders': completedOrders,
  };

  factory ShiftCloseSummary.fromJson(Map<String, dynamic> json) {
    return ShiftCloseSummary(
      totalRevenue: (json['totalRevenue'] as num?)?.toDouble() ?? 0,
      totalOrders: (json['totalOrders'] as num?)?.toInt() ?? 0,
      completedOrders: (json['completedOrders'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One business shift. All sales, counters and analytics belong to a shift.
///
/// Shifts never reset at midnight. A shift opens when the Owner taps Open Shop
/// and ends only when the Owner closes it.
class Shift {
  const Shift({
    required this.id,
    required this.openedAt,
    required this.openedBy,
    required this.openedByName,
    this.closedAt,
    this.closedBy,
    this.closedByName,
    this.status = ShiftStatus.open,
    this.orderSequence = 0,
    required this.lastActivityAt,
    this.summary,
  });

  final String id;
  final DateTime openedAt;
  final String openedBy;
  final String openedByName;
  final DateTime? closedAt;
  final String? closedBy;
  final String? closedByName;
  final ShiftStatus status;

  /// Last kitchen order number given in this shift.
  final int orderSequence;

  /// Last time a staff member changed an order. Used to detect stale shifts.
  final DateTime lastActivityAt;
  final ShiftCloseSummary? summary;

  bool get isOpen => status == ShiftStatus.open;

  Duration durationAt(DateTime now) => (closedAt ?? now).difference(openedAt);

  Shift copyWith({
    ShiftStatus? status,
    DateTime? closedAt,
    String? closedBy,
    String? closedByName,
    int? orderSequence,
    DateTime? lastActivityAt,
    ShiftCloseSummary? summary,
  }) {
    return Shift(
      id: id,
      openedAt: openedAt,
      openedBy: openedBy,
      openedByName: openedByName,
      closedAt: closedAt ?? this.closedAt,
      closedBy: closedBy ?? this.closedBy,
      closedByName: closedByName ?? this.closedByName,
      status: status ?? this.status,
      orderSequence: orderSequence ?? this.orderSequence,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      summary: summary ?? this.summary,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'openedAt': openedAt.toIso8601String(),
    'openedBy': openedBy,
    'openedByName': openedByName,
    'closedAt': closedAt?.toIso8601String(),
    'closedBy': closedBy,
    'closedByName': closedByName,
    'status': status.name,
    'orderSequence': orderSequence,
    'lastActivityAt': lastActivityAt.toIso8601String(),
    'summary': summary?.toJson(),
  };

  factory Shift.fromJson(Map<String, dynamic> json, {String? id}) {
    final rawSummary = json['summary'];
    return Shift(
      id: id ?? (json['id'] as String? ?? ''),
      openedAt: parseDate(json['openedAt']) ?? DateTime.now(),
      openedBy: json['openedBy'] as String? ?? '',
      openedByName: json['openedByName'] as String? ?? '',
      closedAt: parseDate(json['closedAt']),
      closedBy: json['closedBy'] as String?,
      closedByName: json['closedByName'] as String?,
      status: ShiftStatus.fromName(json['status']),
      orderSequence: (json['orderSequence'] as num?)?.toInt() ?? 0,
      lastActivityAt:
          parseDate(json['lastActivityAt']) ??
          parseDate(json['openedAt']) ??
          DateTime.now(),
      summary: rawSummary is Map
          ? ShiftCloseSummary.fromJson(Map<String, dynamic>.from(rawSummary))
          : null,
    );
  }
}
