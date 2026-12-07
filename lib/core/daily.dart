import 'trace_catalog.dart';

/// Lesson of the day: one Trace Art picture per calendar day (the same on
/// every phone), skipping the dark Neon pictures.
TraceItem lessonOfTheDay([DateTime? now]) {
  final d = now ?? DateTime.now();
  final items = kTraceItems.where((i) => !i.isNeon).toList();
  final dayNumber =
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
  return items[dayNumber % items.length];
}

/// Time left until midnight (when the lesson and daily challenges change).
Duration untilMidnight([DateTime? now]) {
  final n = now ?? DateTime.now();
  final midnight = DateTime(n.year, n.month, n.day + 1);
  return midnight.difference(n);
}

String hhmmss(Duration d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}
