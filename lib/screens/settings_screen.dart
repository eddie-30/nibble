import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../settings.dart';
import '../theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ValueListenableBuilder(
        valueListenable: Hive.box('settings').listenable(),
        builder: (context, Box box, _) {
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _section(
                context,
                'Meal reminders',
                'Remind me around my usual meal times.',
                Switch(
                  value: remindersOn,
                  onChanged: (v) => box.put('remindersOn', v),
                ),
              ),
              _section(
                context,
                'Remind me before',
                'How early the reminder arrives.',
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in [5, 10, 15, 20, 30])
                      ChoiceChip(
                        label: Text('$m min'),
                        selected: leadMinutes == m,
                        onSelected: (_) => box.put('lead', m),
                      ),
                  ],
                ),
              ),
              _section(
                context,
                'Late-night meals start at',
                'Meals at or after this time turn the app red.',
                Wrap(
                  spacing: 8,
                  children: [
                    for (final h in [21, 22, 23])
                      ChoiceChip(
                        label: Text('${h - 12} PM'),
                        selected: lateHour == h,
                        onSelected: (_) => box.put('lateHour', h),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _section(
      BuildContext context, String title, String hint, Widget control) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              if (control is Switch) control,
            ],
          ),
          const SizedBox(height: 4),
          Text(hint, style: TextStyle(fontSize: 13, color: context.muted)),
          if (control is! Switch) ...[
            const SizedBox(height: 12),
            control,
          ],
        ],
      ),
    );
  }
}