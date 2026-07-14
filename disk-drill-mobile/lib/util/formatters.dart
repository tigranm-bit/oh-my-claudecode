import 'package:intl/intl.dart';

/// Human-readable byte size, e.g. `2.4 MB`.
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var size = bytes.toDouble();
  var unit = 0;
  while (size >= 1024 && unit < units.length - 1) {
    size /= 1024;
    unit++;
  }
  final precision = size >= 100 || unit == 0 ? 0 : 1;
  return '${size.toStringAsFixed(precision)} ${units[unit]}';
}

/// Full date + time label, e.g. `14 Jul 2026, 09:41`.
String formatDateTime(DateTime dt) =>
    DateFormat('d MMM yyyy, HH:mm').format(dt.toLocal());

/// Short date label, e.g. `14 Jul 2026`.
String formatDate(DateTime dt) => DateFormat('d MMM yyyy').format(dt.toLocal());

/// Truncate a long filesystem path for single-line display, keeping the tail.
String truncatePath(String path, {int max = 48}) {
  if (path.length <= max) return path;
  final tail = path.substring(path.length - (max - 1));
  return '…$tail';
}
