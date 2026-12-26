import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Document store on top of SharedPreferences. Used only in Local Mode.
///
/// Every collection is a JSON list under one key. Writes emit on a per-key
/// broadcast stream so repositories can expose realtime streams like Firestore.
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;
  final Map<String, StreamController<void>> _controllers = {};

  StreamController<void> _controller(String key) {
    return _controllers.putIfAbsent(
      key,
      () => StreamController<void>.broadcast(),
    );
  }

  Stream<void> watch(String key) => _controller(key).stream;

  void _emit(String key) {
    final controller = _controllers[key];
    if (controller != null && !controller.isClosed) controller.add(null);
  }

  List<Map<String, dynamic>> readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
      // Corrupt local data is treated as an empty collection.
    }
    return [];
  }

  Future<void> writeList(String key, List<Map<String, dynamic>> items) async {
    await _prefs.setString(key, jsonEncode(items));
    _emit(key);
  }

  Map<String, dynamic>? readMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Corrupt local data is treated as missing.
    }
    return null;
  }

  Future<void> writeMap(String key, Map<String, dynamic> value) async {
    await _prefs.setString(key, jsonEncode(value));
    _emit(key);
  }

  Future<void> remove(String key) async {
    await _prefs.remove(key);
    _emit(key);
  }

  Stream<List<Map<String, dynamic>>> watchList(String key) async* {
    yield readList(key);
    yield* watch(key).map((_) => readList(key));
  }

  Stream<Map<String, dynamic>?> watchMap(String key) async* {
    yield readMap(key);
    yield* watch(key).map((_) => readMap(key));
  }

  bool isFlagSet(String key) => _prefs.getBool(key) ?? false;

  Future<void> setFlag(String key) => _prefs.setBool(key, true);

  int? getInt(String key) => _prefs.getInt(key);

  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);
}

/// Local collection and document keys.
abstract final class StoreKeys {
  static const users = 'sc_users';
  static const session = 'sc_session';
  static const menu = 'sc_menu';
  static const orders = 'sc_orders';
  static const shifts = 'sc_shifts';
  static const settings = 'sc_settings';

  static const seedUsersFlag = 'sc_seed_users_v1';

  /// Version of the menu seed currently stored on this device.
  static const menuSeedVersion = 'sc_menu_seed_version';

  static String analytics(String shiftId) => 'sc_analytics_$shiftId';
}
