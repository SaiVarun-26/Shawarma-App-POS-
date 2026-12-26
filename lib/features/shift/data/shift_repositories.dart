import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/local_store.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/ids.dart';
import '../../auth/domain/app_user.dart';
import '../domain/shift.dart';
import '../domain/shift_repository.dart';

Map<String, dynamic> _shiftToFirestore(Shift shift) => {
  ...shift.toJson(),
  'openedAt': Timestamp.fromDate(shift.openedAt),
  'closedAt': shift.closedAt == null
      ? null
      : Timestamp.fromDate(shift.closedAt!),
  'lastActivityAt': Timestamp.fromDate(shift.lastActivityAt),
};

class LocalShiftRepository implements ShiftRepository {
  LocalShiftRepository(this._store);

  final LocalStore _store;

  @override
  Stream<Shift?> watchActiveShift() {
    return _store.watchList(StoreKeys.shifts).map((rows) {
      final open = rows
          .map((row) => Shift.fromJson(row))
          .where((shift) => shift.isOpen)
          .toList()
        ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
      return open.isEmpty ? null : open.first;
    });
  }

  @override
  Stream<List<Shift>> watchRecentShifts({int limit = 10}) {
    return _store.watchList(StoreKeys.shifts).map((rows) {
      final closed = rows
          .map((row) => Shift.fromJson(row))
          .where((shift) => !shift.isOpen)
          .toList()
        ..sort(
          (a, b) => (b.closedAt ?? b.openedAt).compareTo(
            a.closedAt ?? a.openedAt,
          ),
        );
      return closed.take(limit).toList();
    });
  }

  @override
  Future<Shift> openShift({required AppUser openedBy}) async {
    final now = DateTime.now();
    final shift = Shift(
      id: newId('shift'),
      openedAt: now,
      openedBy: openedBy.uid,
      openedByName: openedBy.name,
      lastActivityAt: now,
    );
    final rows = _store.readList(StoreKeys.shifts)..add(shift.toJson());
    await _store.writeList(StoreKeys.shifts, rows);
    return shift;
  }

  @override
  Future<Shift> closeShift({
    required Shift shift,
    required AppUser closedBy,
    required ShiftCloseSummary summary,
  }) async {
    final now = DateTime.now();
    final closed = shift.copyWith(
      status: ShiftStatus.closed,
      closedAt: now,
      closedBy: closedBy.uid,
      closedByName: closedBy.name,
      summary: summary,
    );
    final rows = _store.readList(StoreKeys.shifts);
    final index = rows.indexWhere((row) => row['id'] == shift.id);
    if (index == -1) throw const AppFailure('Shift not found.');
    rows[index] = closed.toJson();
    await _store.writeList(StoreKeys.shifts, rows);
    await _store.writeMap(StoreKeys.analytics(shift.id), {
      ...summary.toJson(),
      'shiftId': shift.id,
      'closedAt': now.toIso8601String(),
    });
    return closed;
  }

  @override
  Future<void> touchActivity(String shiftId) {
    return _update(shiftId, (shift) => shift.copyWith(lastActivityAt: DateTime.now()));
  }

  @override
  Future<void> recordOrderPlaced(String shiftId, int sequence) {
    return _update(
      shiftId,
      (shift) => shift.copyWith(
        orderSequence: sequence,
        lastActivityAt: DateTime.now(),
      ),
    );
  }

  Future<void> _update(String shiftId, Shift Function(Shift) change) async {
    final rows = _store.readList(StoreKeys.shifts);
    final index = rows.indexWhere((row) => row['id'] == shiftId);
    if (index == -1) return;
    rows[index] = change(Shift.fromJson(rows[index])).toJson();
    await _store.writeList(StoreKeys.shifts, rows);
  }
}

class FirebaseShiftRepository implements ShiftRepository {
  FirebaseShiftRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _shifts =>
      _firestore.collection('shifts');

  @override
  Stream<Shift?> watchActiveShift() {
    return _shifts
        .where('status', isEqualTo: ShiftStatus.open.name)
        .limit(20)
        .snapshots()
        .map((snapshot) {
          final open = snapshot.docs
              .map((doc) => Shift.fromJson(doc.data(), id: doc.id))
              .toList()
            ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
          return open.isEmpty ? null : open.first;
        });
  }

  @override
  Stream<List<Shift>> watchRecentShifts({int limit = 10}) {
    return _shifts
        .where('status', isEqualTo: ShiftStatus.closed.name)
        .limit(40)
        .snapshots()
        .map((snapshot) {
          final closed = snapshot.docs
              .map((doc) => Shift.fromJson(doc.data(), id: doc.id))
              .toList()
            ..sort(
              (a, b) => (b.closedAt ?? b.openedAt).compareTo(
                a.closedAt ?? a.openedAt,
              ),
            );
          return closed.take(limit).toList();
        });
  }

  @override
  Future<Shift> openShift({required AppUser openedBy}) async {
    final doc = _shifts.doc();
    final now = DateTime.now();
    final shift = Shift(
      id: doc.id,
      openedAt: now,
      openedBy: openedBy.uid,
      openedByName: openedBy.name,
      lastActivityAt: now,
    );
    await doc.set(_shiftToFirestore(shift));
    return shift;
  }

  @override
  Future<Shift> closeShift({
    required Shift shift,
    required AppUser closedBy,
    required ShiftCloseSummary summary,
  }) async {
    final now = DateTime.now();
    final closed = shift.copyWith(
      status: ShiftStatus.closed,
      closedAt: now,
      closedBy: closedBy.uid,
      closedByName: closedBy.name,
      summary: summary,
    );
    await _shifts.doc(shift.id).update(_shiftToFirestore(closed));
    // Archived snapshot used for long-term business history.
    await _firestore.collection('analytics').doc(shift.id).set({
      ...summary.toJson(),
      'shiftId': shift.id,
      'openedAt': Timestamp.fromDate(shift.openedAt),
      'closedAt': Timestamp.fromDate(now),
    });
    return closed;
  }

  @override
  Future<void> touchActivity(String shiftId) {
    return _shifts.doc(shiftId).update({
      'lastActivityAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  @override
  Future<void> recordOrderPlaced(String shiftId, int sequence) {
    return _shifts.doc(shiftId).update({
      'orderSequence': sequence,
      'lastActivityAt': Timestamp.fromDate(DateTime.now()),
    });
  }
}
