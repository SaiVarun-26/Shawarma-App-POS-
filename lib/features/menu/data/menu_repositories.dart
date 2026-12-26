import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/local_store.dart';
import '../domain/menu_item.dart';
import '../domain/menu_repository.dart';

List<MenuItem> _sorted(List<MenuItem> items) {
  items.sort((a, b) {
    final byOrder = a.displayOrder.compareTo(b.displayOrder);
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
  Future<void> ensureSeeded(List<MenuItem> seed, {required int version}) async {
    final stored = _store.getInt(StoreKeys.menuSeedVersion) ?? 0;
    if (stored >= version) return;
    await _store.writeList(
      StoreKeys.menu,
      seed.map((item) => item.toJson()).toList(),
    );
    await _store.setInt(StoreKeys.menuSeedVersion, version);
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

  /// Seed marker kept outside the menu collection (settings/menuSeed).
  DocumentReference<Map<String, dynamic>> get _seedMarker =>
      _firestore.collection('settings').doc('menuSeed');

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
  Future<void> ensureSeeded(List<MenuItem> seed, {required int version}) async {
    try {
      final marker = await _seedMarker.get();
      final stored = (marker.data()?['version'] as num?)?.toInt() ?? 0;
      if (stored >= version) return;
      // Replace the whole menu collection: removes placeholder items and
      // writes the current seed. A later version bump replaces it again.
      final existing = await _menu.get();
      final batch = _firestore.batch();
      for (final doc in existing.docs) {
        batch.delete(doc.reference);
      }
      for (final item in seed) {
        batch.set(_menu.doc(item.id), item.toJson());
      }
      batch.set(_seedMarker, {
        'version': version,
        'productCount': seed.length,
        'seededAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (error) {
      // Seeding is best effort on every sign-in; it retries next time.
      developer.log('Menu seed skipped: $error', name: 'menu');
    }
  }

  @override
  Future<void> upsertItem(MenuItem item) => _menu.doc(item.id).set(item.toJson());

  @override
  Future<void> deleteItem(String itemId) => _menu.doc(itemId).delete();
}
