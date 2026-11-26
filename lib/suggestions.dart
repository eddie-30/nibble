import 'package:hive_flutter/hive_flutter.dart';
import 'models/meal_log.dart';

/// Foods you've logged for this meal type, most common first.
List<String> foodSuggestions(MealType type, {int limit = 5}) {
  final counts = <String, int>{};
  final latest = <String, DateTime>{};
  final display = <String, String>{};

  for (final m in Hive.box('meals').values) {
    final log = MealLog.fromMap(m as Map);
    final note = log.note?.trim();
    if (log.type != type || note == null || note.isEmpty) continue;
    final key = note.toLowerCase();
    counts[key] = (counts[key] ?? 0) + 1;
    if (latest[key] == null || log.time.isAfter(latest[key]!)) {
      latest[key] = log.time;
      display[key] = note;
    }
  }

  final keys = counts.keys.toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : latest[b]!.compareTo(latest[a]!);
    });
  return [for (final k in keys.take(limit)) display[k]!];
}