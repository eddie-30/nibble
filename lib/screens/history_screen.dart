import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../clock.dart';
import '../models/meal_log.dart';
import '../theme.dart';
import 'log_screen.dart';
import 'today_screen.dart'; // MealRow, deleteMeal, cap, dateLabel

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  String _dayTitle(DateTime d) {
    final now = DateTime.now();
    final diff = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(d.year, d.month, d.day))
        .inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return dateLabel(d);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('History',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListenableBuilder(
        listenable: appChanges,
        builder: (context, _) {
          final meals = Hive.box('meals')
              .values
              .map((m) => MealLog.fromMap(m as Map))
              .toList()
            ..sort((a, b) => b.time.compareTo(a.time));

          if (meals.isEmpty) {
            return Center(
              child: Text('No meals logged yet.',
                  style: TextStyle(color: context.muted)),
            );
          }

          final counts = <DateTime, int>{};
          for (final m in meals) {
            final day = DateTime(m.time.year, m.time.month, m.time.day);
            counts[day] = (counts[day] ?? 0) + 1;
          }

          final children = <Widget>[];
          DateTime? lastDay;
          for (final m in meals) {
            final day = DateTime(m.time.year, m.time.month, m.time.day);
            if (day != lastDay) {
              final n = counts[day]!;
              children.add(Padding(
                padding: EdgeInsets.fromLTRB(4, lastDay == null ? 0 : 14, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(_dayTitle(day),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                    ),
                    Text('$n meal${n == 1 ? '' : 's'}',
                        style: TextStyle(fontSize: 13, color: context.muted)),
                  ],
                ),
              ));
              lastDay = day;
            }
            children.add(_item(context, m));
          }

          return ListView(
            padding: const EdgeInsets.all(24),
            children: children,
          );
        },
      ),
    );
  }

  Widget _item(BuildContext context, MealLog m) {
    final time = TimeOfDay.fromDateTime(m.time).format(context);
    final note = m.note;
    return Dismissible(
      key: ValueKey(m.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 24),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: red,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => deleteMeal(context, m),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LogScreen(editing: m)),
        ),
        child: MealRow(
          title: cap(m.type.name),
          subtitle: note == null ? time : '$time · $note',
          chip: m.isLate ? 'Late' : cap(m.rating.name),
          done: true,
          onDelete: () => deleteMeal(context, m),
        ),
      ),
    );
  }
}