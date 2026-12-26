import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/core_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../menu/domain/menu_item.dart';
import '../../orders/domain/order.dart';
import '../../shift/domain/shift.dart';
import '../domain/cart.dart';

final cartControllerProvider =
    NotifierProvider<CartController, CartState>(CartController.new);

class CartController extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  void addItem(MenuItem item, MenuVariant variant, {String? note}) {
    final cleanNote = note?.trim().isEmpty ?? true ? null : note!.trim();
    final existingIndex = state.items.indexWhere(
      (line) =>
          line.menuItemId == item.id &&
          line.variantId == variant.id &&
          line.note == cleanNote,
    );
    if (existingIndex != -1) {
      final updated = [...state.items];
      final line = updated[existingIndex];
      updated[existingIndex] = line.copyWith(quantity: line.quantity + 1);
      state = state.copyWith(items: updated);
      return;
    }
    final line = CartItem(
      lineId: '${item.id}|${variant.id}|${cleanNote ?? ''}',
      menuItemId: item.id,
      name: item.name,
      category: item.category,
      variantId: variant.id,
      variantLabel: variant.label,
      unitPrice: variant.price,
      note: cleanNote,
    );
    state = state.copyWith(items: [...state.items, line]);
  }

  void increment(String lineId) {
    state = state.copyWith(
      items: [
        for (final line in state.items)
          line.lineId == lineId ? line.copyWith(quantity: line.quantity + 1) : line,
      ],
    );
  }

  void decrement(String lineId) {
    final updated = <CartItem>[];
    for (final line in state.items) {
      if (line.lineId != lineId) {
        updated.add(line);
      } else if (line.quantity > 1) {
        updated.add(line.copyWith(quantity: line.quantity - 1));
      }
    }
    state = state.copyWith(items: updated);
  }

  void remove(String lineId) {
    state = state.copyWith(
      items: state.items.where((line) => line.lineId != lineId).toList(),
    );
  }

  void setLineNote(String lineId, String note) {
    final clean = note.trim().isEmpty ? null : note.trim();
    final updated = <CartItem>[];
    for (final line in state.items) {
      if (line.lineId == lineId) {
        // Re-key the line so equal item + variant + note merge again.
        final newLineId = '${line.menuItemId}|${line.variantId}|${clean ?? ''}';
        final merged = updated.indexWhere((l) => l.lineId == newLineId);
        if (merged != -1) {
          final target = updated[merged];
          updated[merged] = target.copyWith(quantity: target.quantity + line.quantity);
        } else {
          updated.add(
            clean == null
                ? CartItem(
                    lineId: newLineId,
                    menuItemId: line.menuItemId,
                    name: line.name,
                    category: line.category,
                    variantId: line.variantId,
                    variantLabel: line.variantLabel,
                    unitPrice: line.unitPrice,
                    quantity: line.quantity,
                  )
                : line.copyWith(note: clean).copyWithLineId(newLineId),
          );
        }
      } else {
        updated.add(line);
      }
    }
    state = state.copyWith(items: updated);
  }

  void clear() {
    state = const CartState();
  }

  void setOrderNote(String note) {
    state = state.copyWith(orderNote: note);
  }

  void setPaymentMethod(PaymentMethod method) {
    state = state.copyWith(paymentMethod: method);
  }

  /// Sends the cart to the kitchen and clears it for the next order.
  Future<Order?> placeOrder({
    required Shift shift,
    required AppUser cashier,
  }) async {
    if (state.isEmpty || state.isPlacing) return null;
    state = state.copyWith(isPlacing: true);
    try {
      final order = await ref.read(orderRepositoryProvider).placeOrder(
        OrderDraft(
          shiftId: shift.id,
          baseSequence: shift.orderSequence,
          items: [for (final line in state.items) line.toOrderItem()],
          paymentMethod: state.paymentMethod,
          notes: state.orderNote.trim(),
          createdBy: cashier.uid,
          createdByName: cashier.name,
        ),
      );
      state = const CartState();
      return order;
    } on AppFailure {
      state = state.copyWith(isPlacing: false);
      rethrow;
    } catch (_) {
      state = state.copyWith(isPlacing: false);
      rethrow;
    }
  }
}

extension on CartItem {
  CartItem copyWithLineId(String newLineId) {
    return CartItem(
      lineId: newLineId,
      menuItemId: menuItemId,
      name: name,
      category: category,
      variantId: variantId,
      variantLabel: variantLabel,
      unitPrice: unitPrice,
      quantity: quantity,
      note: note,
    );
  }
}
