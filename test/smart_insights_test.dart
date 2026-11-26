import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nibble/models/meal_log.dart';
import 'package:nibble/smart_insights.dart';

late Directory dir;

DateTime daysAgo(int n) {
  final d = DateTime.now().subtract(Duration(days: n));
  return DateTime(d.year, d.month, d.day);
}

void add(MealType type, DateTime day, int h, int m,
    {Rating rating = Rating.okay}) {
  final t = DateTime(day.year, day.month, day.day, h, m);
  final id = '${t.microsecondsSinceEpoch}_${type.name}';
  Hive.box('meals').put(
    id,
    MealLog(id: id, time: t, type: type, rating: rating).toMap(),
  );
}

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

  test('no data gives no insights', () {
    expect(smartInsights(), isEmpty);
  });

  test('counts a streak of full days', () {
    for (var i = 1; i <= 3; i++) {
      add(MealType.breakfast, daysAgo(i), 8, 0);
      add(MealType.lunch, daysAgo(i), 13, 0);
      add(MealType.dinner, daysAgo(i), 19, 0);
    }
    final titles = smartInsights().map((i) => i.title);
    expect(titles, contains('3 days in a row'));
  });

  test('spots lunch drifting later', () {
    for (var i = 8; i <= 10; i++) {
      add(MealType.lunch, daysAgo(i), 12, 0);
    }
    for (var i = 1; i <= 3; i++) {
      add(MealType.lunch, daysAgo(i), 12, 30);
    }
    final titles = smartInsights().map((i) => i.title);
    expect(titles, contains('Lunch is drifting later'));
  });

  test('links bad ratings to late meals', () {
    for (var i = 1; i <= 3; i++) {
      add(MealType.dinner, daysAgo(i), 23, 0, rating: Rating.bad);
    }
    final titles = smartInsights().map((i) => i.title);
    expect(titles, contains('Late meals and bad ratings'));
  });
}