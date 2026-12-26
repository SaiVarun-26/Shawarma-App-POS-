import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/local_store.dart';
import '../domain/menu_item.dart';
import '../domain/menu_repository.dart';

List<MenuItem> _sorted(List<MenuItem> items) {
  items.sort((a, b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    return byOrder != 0 ? byOrder : a.name.compareTo(b.name);
  });
  return items;
}

class LocalMenuRepository implements MenuRepository {
  LocalMenuRepository(this._store);

  final LocalStore _store;

  @override
  Stream<List<MenuItem>> watchMenu() {
    return _store.watchList(StoreKeys.menu).map(
      (rows) => _sorted(rows.map((row) => MenuItem.fromJson(row)).toList()),
    );
  }

  @override
  Future<void> ensureSeeded(List<MenuItem> seed) async {
    if (_store.readList(StoreKeys.menu).isNotEmpty) return;
    await _store.writeList(
      StoreKeys.menu,
      seed.map((item) => item.toJson()).toList(),
    );
  }

  @override
  Future<void> upsertItem(MenuItem item) async {
    final rows = _store.readList(StoreKeys.menu);
    final index = rows.indexWhere((row) => row['id'] == item.id);
    if (index == -1) {
      rows.add(item.toJson());
    } else {
      rows[index] = item.toJson();
    }
    await _store.writeList(StoreKeys.menu, rows);
  }

  @override
  Future<void> deleteItem(String itemId) async {
    final rows = _store.readList(StoreKeys.menu)
      ..removeWhere((row) => row['id'] == itemId);
    await _store.writeList(StoreKeys.menu, rows);
  }
}

class FirebaseMenuRepository implements MenuRepository {
  FirebaseMenuRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _menu =>
      _firestore.collection('menu');

  @override
  Stream<List<MenuItem>> watchMenu() {
    return _menu.snapshots().map((snapshot) {
      return _sorted(
        snapshot.docs
            .map((doc) => MenuItem.fromJson(doc.data(), id: doc.id))
            .toList(),
      );
    });
  }

  @override
  Future<void> ensureSeeded(List<MenuItem> seed) async {
    try {
      final existing = await _menu.limit(1).get();
      if (existing.docs.isNotEmpty) return;
      final batch = _firestore.batch();
      for (final item in seed) {
        batch.set(_menu.doc(item.id), item.toJson());
      }
      await batch.commit();
    } catch (error) {
      // Seeding is best effort. The Owner can seed from Menu Management.
      developer.log('Menu seed skipped: $error', name: 'menu');
    }
  }

  @override
  Future<void> upsertItem(MenuItem item) => _menu.doc(item.id).set(item.toJson());

  @override
  Future<void> deleteItem(String itemId) => _menu.doc(itemId).delete();
}
