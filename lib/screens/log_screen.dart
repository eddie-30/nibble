import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/meal_log.dart';
import '../notifications.dart';
import '../suggestions.dart';
import '../theme.dart';
import 'today_screen.dart' show dateLabel;

class LogScreen extends StatefulWidget {
  final MealType initialType;
  final MealLog? editing;
  const LogScreen({super.key, this.initialType = MealType.lunch, this.editing});

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  late MealType _type = widget.editing?.type ?? widget.initialType;
  late Rating _rating = widget.editing?.rating ?? Rating.good;
  late DateTime _when = widget.editing?.time ?? DateTime.now();
  late bool _customTime = widget.editing != null;
  late final TextEditingController _note = TextEditingController(
    text: widget.editing?.note ?? '',
  );

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (time == null || !mounted) return;

    var picked = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (picked.isAfter(now)) picked = now; // can't log the future
    setState(() {
      _when = picked;
      _customTime = true;
    });
  }

  Future<void> _save() async {
    final now = DateTime.now();
    final editing = widget.editing;
    final when = _customTime ? _when : now;
    final text = _note.text.trim();
    final log = MealLog(
      id: editing?.id ?? now.microsecondsSinceEpoch.toString(),
      time: when,
      type: _type,
      rating: _rating,
      note: text.isEmpty ? null : text,
    );
    final timeLabel = TimeOfDay.fromDateTime(when).format(context);

    await Hive.box('meals').put(log.id, log.toMap());

    // Only warn if the late meal just happened, not for one logged afterwards.
    if (editing == null && log.isLate && now.difference(when).inMinutes < 120) {
      await showLateWarning(timeLabel);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _customTime ? _when : DateTime.now();
    final timeText = TimeOfDay.fromDateTime(shown).format(context);
    final whenText = _customTime
        ? '${dateLabel(shown)} · $timeText'
        : 'Now · $timeText';
    final foods = foodSuggestions(_type);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          widget.editing == null ? 'Log a meal' : 'Edit meal',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('When', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Material(
            color: context.card,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _pickTime,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        whenText,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      _customTime ? 'Change' : 'Set time',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.accentText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_customTime && widget.editing == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() {
                  _customTime = false;
                  _when = DateTime.now();
                }),
                child: const Text('Back to now'),
              ),
            ),
          const SizedBox(height: 22),
          const Text('Meal', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final t in MealType.values)
                ChoiceChip(
                  label: Text(t.name[0].toUpperCase() + t.name.substring(1)),
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'How was it?',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final r in Rating.values)
                ChoiceChip(
                  label: Text(r.name[0].toUpperCase() + r.name.substring(1)),
                  selected: _rating == r,
                  onSelected: (_) => setState(() => _rating = r),
                ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'What did you eat? (optional)',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Rice, grilled chicken, salad',
              filled: true,
              fillColor: context.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (foods.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Your usual ${_type.name}',
              style: TextStyle(fontSize: 13, color: context.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final f in foods)
                  ActionChip(
                    label: Text(f),
                    onPressed: () => setState(() => _note.text = f),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 24),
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
              onPressed: _save,
              child: Text(
                widget.editing == null ? 'Save meal' : 'Save changes',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
