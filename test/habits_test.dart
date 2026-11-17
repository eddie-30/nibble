import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nibble/habits.dart';
import 'package:nibble/models/meal_log.dart';

late Directory dir;

void addMeal(MealType type, DateTime time) {
  final id = '${time.microsecondsSinceEpoch}_${type.name}';
  Hive.box('meals').put(
    id,
    MealLog(id: id, time: time, type: type, rating: Rating.okay).toMap(),
  );
}

/// Recent calendar days (not today) that are weekdays or weekend days.
List<DateTime> recentDays({required bool weekend, required int count}) {
  final out = <DateTime>[];
  for (var i = 1; i <= 13 && out.length < count; i++) {
    final d = DateTime.now().subtract(Duration(days: i));
    if ((d.weekday >= 6) == weekend) {
      out.add(DateTime(d.year, d.month, d.day));
    }
  }
  return out;
}

DateTime at(DateTime day, int hour, int minute) =>
    DateTime(day.year, day.month, day.day, hour, minute);

void main() {
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nibble_test');
    Hive.init(dir.path);
    await Hive.openBox('meals');
    await Hive.openBox('settings');
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  group('typicalMinutes', () {
    test('returns null with fewer than 3 logs', () {
      final days = recentDays(weekend: false, count: 2);
      addMeal(MealType.lunch, at(days[0], 12, 0));
      addMeal(MealType.lunch, at(days[1], 12, 0));
      expect(typicalMinutes(MealType.lunch, forDay: days[0]), isNull);
    });

    test('uses the median, so one odd day barely matters', () {
      final days = recentDays(weekend: false, count: 3);
      addMeal(MealType.lunch, at(days[0], 12, 0));
      addMeal(MealType.lunch, at(days[1], 12, 10));
      addMeal(MealType.lunch, at(days[2], 15, 0)); // the odd one
      expect(typicalMinutes(MealType.lunch, forDay: days[0]), 12 * 60 + 10);
    });

    test('learns weekday and weekend times separately', () {
      final weekdays = recentDays(weekend: false, count: 3);
      final weekends = recentDays(weekend: true, count: 3);
      for (final d in weekdays) {
        addMeal(MealType.lunch, at(d, 12, 0));
      }
      for (final d in weekends) {
        addMeal(MealType.lunch, at(d, 14, 0));
      }
      expect(typicalMinutes(MealType.lunch, forDay: weekdays[0]), 12 * 60);
      expect(typicalMinutes(MealType.lunch, forDay: weekends[0]), 14 * 60);
    });

    test('falls back to all days when a day type has too few logs', () {
      final weekdays = recentDays(weekend: false, count: 3);
      final weekends = recentDays(weekend: true, count: 1);
      for (final d in weekdays) {
        addMeal(MealType.lunch, at(d, 12, 0));
      }
      addMeal(MealType.lunch, at(weekends[0], 15, 0));
      expect(typicalMinutes(MealType.lunch, forDay: weekends[0]), 12 * 60);
    });

    test('ignores logs older than 14 days', () {
      for (var i = 20; i <= 22; i++) {
        final d = DateTime.now().subtract(Duration(days: i));
        addMeal(MealType.lunch, at(d, 12, 0));
      }
      expect(typicalMinutes(MealType.lunch), isNull);
    });
  });

  group('MealLog.isLate', () {
    MealLog logAt(int hour, int minute) => MealLog(
          id: 'x',
          time: DateTime(2026, 1, 1, hour, minute),
          type: MealType.snack,
          rating: Rating.okay,
        );

    test('follows the late-night setting', () {
      Hive.box('settings').put('lateHour', 22);
      expect(logAt(21, 59).isLate, isFalse);
      expect(logAt(22, 30).isLate, isTrue);

      Hive.box('settings').put('lateHour', 23);
      expect(logAt(22, 30).isLate, isFalse);
    });
  });

  group('formatMinutes', () {
    test('formats times of day', () {
      expect(formatMinutes(0), '12:00 AM');
      expect(formatMinutes(7 * 60 + 53), '7:53 AM');
      expect(formatMinutes(12 * 60), '12:00 PM');
      expect(formatMinutes(13 * 60 + 5), '1:05 PM');
    });
  });
}