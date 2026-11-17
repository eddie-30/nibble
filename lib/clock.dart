import 'dart:async';
import 'package:flutter/widgets.dart';
import 'notifications.dart';

/// Bump this to make screens re-read the current time.
final ValueNotifier<int> clockTick = ValueNotifier(0);

/// Re-reads the time everywhere and reschedules reminders.
void refreshNow() {
  clockTick.value++;
  scheduleReminders();
}

/// Refreshes when the app returns to the foreground, and once a minute.
class ClockRefresher with WidgetsBindingObserver {
  Timer? _timer;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(
        const Duration(minutes: 1), (_) => clockTick.value++);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshNow();
  }
}