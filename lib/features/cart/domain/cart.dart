import '../../menu/domain/menu_item.dart';
import '../../orders/domain/order.dart';

/// One line of the cashier cart. A line is identified by menu item, variant
/// and customization note, so equal lines merge into one quantity.
class CartItem {
  const CartItem({
    required this.lineId,
    required this.menuItemId,
    required this.name,
    required this.category,
    required this.variantId,
    required this.variantLabel,
    required this.unitPrice,
    this.quantity = 1,
    this.note,
  });

  final String lineId;
  final String menuItemId;
  final String name;
  final MenuCategory category;
  final String variantId;
  final String variantLabel;
  final double unitPrice;
  final int quantity;

  /// Per-item customization, for example "No onion".
  final String? note;

  double get lineTotal => unitPrice * quantity;

  CartItem copyWith({int? quantity, String? note, bool clearNote = false}) {
    return CartItem(
      lineId: lineId,
      menuItemId: menuItemId,
      name: name,
      category: category,
      variantId: variantId,
      variantLabel: variantLabel,
      unitPrice: unitPrice,
      quantity: quantity ?? this.quantity,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  OrderItem toOrderItem() {
    return OrderItem(
      menuItemId: menuItemId,
      name: name,
      category: category,
      variantLabel: variantLabel,
      unitPrice: unitPrice,
      quantity: quantity,
      note: note,
    );
  }
}

class CartState {
  const CartState({
    this.items = const [],
    this.paymentMethod = PaymentMethod.cash,
    this.orderNote = '',
    this.isPlacing = false,
  });

  final List<CartItem> items;

  /// Exactly one payment method is always selected. Cash is the default.
  final PaymentMethod paymentMethod;
  final String orderNote;
  final bool isPlacing;

  bool get isEmpty => items.isEmpty;

  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);

  double get subtotal =>
      items.fold(0, (sum, item) => sum + item.lineTotal);

  double get grandTotal => subtotal;

  CartState copyWith({
    List<CartItem>? items,
    PaymentMethod? paymentMethod,
    String? orderNote,
    bool? isPlacing,
  }) {
    return CartState(
      items: items ?? this.items,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      orderNote: orderNote ?? this.orderNote,
      isPlacing: isPlacing ?? this.isPlacing,
    );
  }
}
