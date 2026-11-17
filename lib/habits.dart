import 'package:hive_flutter/hive_flutter.dart';
import 'models/meal_log.dart';

export 'settings.dart';

bool _isWeekend(DateTime d) => d.weekday >= 6;

/// Typical time for a meal on the kind of day [forDay] is (weekday or
/// weekend). Falls back to all days if there's too little data.
int? typicalMinutes(MealType type,
    {DateTime? forDay, int days = 14, int minLogs = 3}) {
  final target = forDay ?? DateTime.now();
  final cutoff = DateTime.now().subtract(Duration(days: days));
  final logs = Hive.box('meals')
      .values
      .map((m) => MealLog.fromMap(m as Map))
      .where((m) => m.type == type && m.time.isAfter(cutoff))
      .toList();

  List<int> minutes(Iterable<MealLog> items) =>
      items.map((m) => m.time.hour * 60 + m.time.minute).toList()..sort();

  final sameKind =
      minutes(logs.where((m) => _isWeekend(m.time) == _isWeekend(target)));
  final all = minutes(logs);

  final pool = sameKind.length >= minLogs ? sameKind : all;
  if (pool.length < minLogs) return null;
  return pool[pool.length ~/ 2]; // the median
}

String formatMinutes(int mins) {
  final h = mins ~/ 60;
  final m = mins % 60;
  final suffix = h >= 12 ? 'PM' : 'AM';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $suffix';
}