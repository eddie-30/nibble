import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'notifications.dart';

/// Bump this to make screens re-read the current time.
final ValueNotifier<int> clockTick = ValueNotifier(0);

/// Re-reads the time everywhere and reschedules reminders.
void refreshNow() {
  clockTick.value++;
  scheduleReminders();
}

/// Fires whenever meals, settings or the clock change.
Listenable get appChanges => Listenable.merge([
      Hive.box('meals').listenable(),
      Hive.box('settings').listenable(),
      clockTick,
    ]);

/// Refresh button for any screen header.
class RefreshButton extends StatelessWidget {
  const RefreshButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Refresh',
        icon: const Icon(Icons.refresh),
        onPressed: refreshNow,
      );
}

/// Refreshes when the app returns to the foreground, and once a minute.
class ClockRefresher with WidgetsBindingObserver {


  void start() {
    WidgetsBinding.instance.addObserver(this);
    Timer.periodic(
        const Duration(minutes: 1), (_) => clockTick.value++);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshNow();
  }
}