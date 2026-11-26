import 'package:hive_flutter/hive_flutter.dart';

Box get _box => Hive.box('settings');

int get leadMinutes => _box.get('lead', defaultValue: 10) as int;
int get lateHour => _box.get('lateHour', defaultValue: 22) as int;
bool get remindersOn => _box.get('remindersOn', defaultValue: true) as bool;
bool get quietOn => _box.get('quietOn', defaultValue: false) as bool;
int get quietStart => _box.get('quietStart', defaultValue: 22) as int;
int get quietEnd => _box.get('quietEnd', defaultValue: 7) as int;

/// True if this minute of the day falls inside the quiet hours.
bool inQuietHours(int minutes) {
  if (!quietOn) return false;
  final m = ((minutes % 1440) + 1440) % 1440; // handles values below 0
  final start = quietStart * 60;
  final end = quietEnd * 60;
  return start > end
      ? (m >= start || m < end) // runs past midnight, e.g. 10 PM to 7 AM
      : (m >= start && m < end);
}