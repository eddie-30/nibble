import 'package:hive_flutter/hive_flutter.dart';
import 'models/meal_log.dart';

class Insight {
  final String title;
  final String body;
  const Insight(this.title, this.body);
}

const _mains = [MealType.breakfast, MealType.lunch, MealType.dinner];

int _median(List<int> v) {
  v.sort();
  return v[v.length ~/ 2];
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _cap(String s) => s[0].toUpperCase() + s.substring(1);

/// Patterns found in your own meal log. Plain statistics, no network.
List<Insight> smartInsights({DateTime? now}) {
  final today = now ?? DateTime.now();
  final meals = Hive.box('meals')
      .values
      .map((m) => MealLog.fromMap(m as Map))
      .toList();
  final out = <Insight>[];

  final weekAgo = today.subtract(const Duration(days: 7));
  final twoWeeksAgo = today.subtract(const Duration(days: 14));

  // 1. A meal drifting earlier or later (this week vs the week before)
  for (final type in _mains) {
    final recent = <int>[];
    final before = <int>[];
    for (final m in meals.where((m) => m.type == type)) {
      final mins = m.time.hour * 60 + m.time.minute;
      if (m.time.isAfter(weekAgo)) {
        recent.add(mins);
      } else if (m.time.isAfter(twoWeeksAgo)) {
        before.add(mins);
      }
    }
    if (recent.length < 3 || before.length < 3) continue;
    final diff = _median(recent) - _median(before);
    if (diff.abs() >= 20) {
      final dir = diff > 0 ? 'later' : 'earlier';
      out.add(Insight(
        '${_cap(type.name)} is drifting $dir',
        'Your usual ${type.name} moved ${diff.abs()} minutes $dir '
            'compared with the week before.',
      ));
    }
  }

  // 2. Where your bad ratings cluster (last 14 days)
  final bad = meals
      .where((m) => m.time.isAfter(twoWeeksAgo) && m.rating == Rating.bad)
      .toList();
  if (bad.length >= 3) {
    final late = bad.where((m) => m.isLate).length;
    if (late / bad.length >= 0.6) {
      out.add(Insight(
        'Late meals and bad ratings',
        '$late of your ${bad.length} bad ratings in the last two weeks '
            'were late-night meals.',
      ));
    } else {
      for (final type in MealType.values) {
        final n = bad.where((m) => m.type == type).length;
        if (n / bad.length >= 0.6) {
          out.add(Insight(
            'Your bad ratings cluster around ${type.name}',
            '$n of your ${bad.length} bad ratings in the last two weeks '
                'were for ${type.name}.',
          ));
          break;
        }
      }
    }
  }

  // 3. Streak of full days with nothing late
  bool fullDay(DateTime d) {
    final day = meals.where((m) => _sameDay(m.time, d)).toList();
    return _mains.every((t) => day.any((m) => m.type == t)) &&
        !day.any((m) => m.isLate);
  }

  var day = DateTime(today.year, today.month, today.day);
  if (!fullDay(day)) {
    day = DateTime(day.year, day.month, day.day - 1); // today may be unfinished
  }
  var streak = 0;
  while (streak < 60 && fullDay(day)) {
    streak++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  if (streak >= 2) {
    out.add(Insight(
      '$streak days in a row',
      'You logged breakfast, lunch and dinner, with nothing late, '
          'for $streak days running.',
    ));
  }

  return out;
}