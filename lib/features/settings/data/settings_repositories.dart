import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/local_store.dart';
import '../domain/business_settings.dart';

class LocalSettingsRepository implements SettingsRepository {
  LocalSettingsRepository(this._store);

  final LocalStore _store;

  @override
  Stream<BusinessSettings> watchSettings() {
    return _store.watchMap(StoreKeys.settings).map(
      (value) => value == null
          ? const BusinessSettings()
          : BusinessSettings.fromJson(value),
    );
  }

  @override
  Future<void> updateSettings(BusinessSettings settings) {
    return _store.writeMap(StoreKeys.settings, settings.toJson());
  }
}

class FirebaseSettingsRepository implements SettingsRepository {
  FirebaseSettingsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _firestore.collection('settings').doc('business');

  @override
  Stream<BusinessSettings> watchSettings() {
    return _doc.snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null
          ? const BusinessSettings()
          : BusinessSettings.fromJson(data);
    });
  }

  @override
  Future<void> updateSettings(BusinessSettings settings) {
    return _doc.set(settings.toJson(), SetOptions(merge: true));
  }
}
