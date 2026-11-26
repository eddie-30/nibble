import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../settings.dart';
import '../theme.dart';
import '../export.dart';
import '../feedback.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Draft values: only written to storage when you press Save.
  late bool _remindersOn = remindersOn;
  late int _lead = leadMinutes;
  late int _lateHour = lateHour;
  late bool _quietOn = quietOn;
  late int _quietStart = quietStart;
  late int _quietEnd = quietEnd;

  String _hourText(int h) =>
      '${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'AM' : 'PM'}';

  bool get _dirty =>
      _remindersOn != remindersOn ||
      _lead != leadMinutes ||
      _lateHour != lateHour ||
      _quietOn != quietOn ||
      _quietStart != quietStart ||
      _quietEnd != quietEnd;

  Future<void> _save() async {
    await Hive.box('settings').putAll({
      'remindersOn': _remindersOn,
      'lead': _lead,
      'lateHour': _lateHour,
      'quietOn': _quietOn,
      'quietStart': _quietStart,
      'quietEnd': _quietEnd,
    });
    if (!mounted) return;
    setState(() {}); // the draft now matches storage, so _dirty is false
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          persist: false,
          duration: Duration(seconds: 2),
          content: Text('Settings saved'),
        ),
      );
  }

  Future<void> _feedback(
    Future<bool> Function() send,
    String failMessage,
  ) async {
    var ok = false;
    try {
      ok = await send();
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: const Duration(seconds: 3),
            content: Text(failMessage),
          ),
        );
    }
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved changes.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text(
            'Settings',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _section(
              context,
              'Meal reminders',
              'Remind me around my usual meal times.',
              Switch(
                value: _remindersOn,
                onChanged: (v) => setState(() => _remindersOn = v),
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
                      selected: _lead == m,
                      onSelected: (_) => setState(() => _lead = m),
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
                      selected: _lateHour == h,
                      onSelected: (_) => setState(() => _lateHour = h),
                    ),
                ],
              ),
            ),
            _section(
              context,
              'Quiet hours',
              'No meal reminders during this time.',
              Switch(
                value: _quietOn,
                onChanged: (v) => setState(() => _quietOn = v),
              ),
            ),
            if (_quietOn) ...[
              _section(
                context,
                'Quiet from',
                'Reminders pause from this time.',
                Wrap(
                  spacing: 8,
                  children: [
                    for (final h in [21, 22, 23, 0])
                      ChoiceChip(
                        label: Text(_hourText(h)),
                        selected: _quietStart == h,
                        onSelected: (_) => setState(() => _quietStart = h),
                      ),
                  ],
                ),
              ),
              _section(
                context,
                'Quiet until',
                'Reminders start again at this time.',
                Wrap(
                  spacing: 8,
                  children: [
                    for (final h in [5, 6, 7, 8, 9])
                      ChoiceChip(
                        label: Text(_hourText(h)),
                        selected: _quietEnd == h,
                        onSelected: (_) => setState(() => _quietEnd = h),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              height: 56,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _dirty ? _save : null,
                child: Text(
                  _dirty ? 'Save changes' : 'All changes saved',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _section(
              context,
              'Your data',
              'Export all your meals as a CSV file you can open in Excel or send to '
                  'someone. Nothing leaves your phone unless you share it.',
              OutlinedButton.icon(
                icon: const Icon(Icons.ios_share),
                label: const Text('Export meals (CSV)'),
                onPressed: () async {
                  if (Hive.box('meals').isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        persist: false,
                        duration: Duration(seconds: 2),
                        content: Text('Nothing to export yet.'),
                      ),
                    );
                    return;
                  }
                  await exportMeals();
                },
              ),
            ),
            if (hasFeedbackWhatsApp || hasFeedbackEmail) ...[
              const SizedBox(height: 14),
              _section(
                context,
                'Send feedback',
                "Tell us what works and what doesn't. Nothing is sent until you "
                    'press send in WhatsApp or your email app.',
                Wrap(
                  spacing: 8,
                  children: [
                    if (hasFeedbackWhatsApp)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text('WhatsApp'),
                        onPressed: () => _feedback(
                          sendFeedbackByWhatsApp,
                          'Could not open WhatsApp.',
                        ),
                      ),
                    if (hasFeedbackEmail)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.mail_outline),
                        label: const Text('Email'),
                        onPressed: () => _feedback(
                          sendFeedbackByEmail,
                          'Could not open an email app.',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    String hint,
    Widget control,
  ) {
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
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (control is Switch) control,
            ],
          ),
          const SizedBox(height: 4),
          Text(hint, style: TextStyle(fontSize: 13, color: context.muted)),
          if (control is! Switch) ...[const SizedBox(height: 12), control],
        ],
      ),
    );
  }
}
