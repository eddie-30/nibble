import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'models/meal_log.dart';

String _csvCell(String? v) => '"${(v ?? '').replaceAll('"', '""')}"';

String _two(int n) => n.toString().padLeft(2, '0');

/// All meals as CSV text, oldest first.
String mealsToCsv() {
  final meals = Hive.box('meals')
      .values
      .map((m) => MealLog.fromMap(m as Map))
      .toList()
    ..sort((a, b) => a.time.compareTo(b.time));

  final out = StringBuffer('date,time,meal,rating,note,late\n');
  for (final m in meals) {
    final t = m.time;
    out.writeln([
      '${t.year}-${_two(t.month)}-${_two(t.day)}',
      '${_two(t.hour)}:${_two(t.minute)}',
      m.type.name,
      m.rating.name,
      _csvCell(m.note),
      m.isLate ? 'yes' : 'no',
    ].join(','));
  }
  return out.toString();
}

/// Opens the phone's share sheet with the meals as a CSV file.
Future<void> exportMeals() async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(utf8.encode(mealsToCsv()), mimeType: 'text/csv')],
      fileNameOverrides: ['nibble-meals.csv'],
      title: 'Nibble meal history',
      subject: 'Nibble meal history',
    ),
  );
}