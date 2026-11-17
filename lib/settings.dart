import 'package:hive_flutter/hive_flutter.dart';

Box get _box => Hive.box('settings');

int get leadMinutes => _box.get('lead', defaultValue: 10) as int;
int get lateHour => _box.get('lateHour', defaultValue: 22) as int;
bool get remindersOn => _box.get('remindersOn', defaultValue: true) as bool;