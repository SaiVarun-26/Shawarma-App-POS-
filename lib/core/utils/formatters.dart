import 'package:intl/intl.dart';

final NumberFormat _money0 = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);
final NumberFormat _money2 = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);
final DateFormat _time = DateFormat('h:mm a');
final DateFormat _date = DateFormat('dd MMM yyyy');
final DateFormat _dateTime = DateFormat('dd MMM yyyy, h:mm a');
final DateFormat _dayLabel = DateFormat('dd MMM');
final DateFormat _hour = DateFormat('h a');

/// Formats an amount in Indian Rupees. Whole amounts have no decimals.
String formatMoney(double value) {
  return value == value.roundToDouble()
      ? _money0.format(value)
      : _money2.format(value);
}

String formatTime(DateTime value) => _time.format(value.toLocal());

String formatDate(DateTime value) => _date.format(value.toLocal());

String formatDateTime(DateTime value) => _dateTime.format(value.toLocal());

String formatDayLabel(DateTime value) => _dayLabel.format(value.toLocal());

String formatHourLabel(int hour) => _hour.format(DateTime(2000, 1, 1, hour));

String formatPercent(double value) => '${value.toStringAsFixed(1)}%';

/// Example: "3h 20m" or "45m".
String formatDuration(Duration duration) {
  if (duration.isNegative) return '0m';
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  if (hours == 0) return '${minutes}m';
  return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
}

/// Short elapsed time for kitchen cards. Example: "4 min", "1h 05m".
String formatElapsed(DateTime from, DateTime now) {
  final diff = now.difference(from);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min';
  return '${diff.inHours}h ${diff.inMinutes.remainder(60).toString().padLeft(2, '0')}m';
}
