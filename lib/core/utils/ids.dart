import 'dart:math';

final Random _random = Random();

/// Short, sortable-enough identifier for Local Mode documents.
String newId(String prefix) {
  final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final salt = _random.nextInt(0xFFFFFF).toRadixString(36);
  return '${prefix}_$time$salt';
}
