import '../habits.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/meal_log.dart';
import '../notifications.dart';
import '../theme.dart';
import '../clock.dart';
import '../smart_insights.dart';

const _amber = Color(0xFFE6BC6A);
const _redish = Color(0xFFC8553D);
const _timelineStart = 5 * 60; // 5 AM
const _timelineEnd = 24 * 60; // midnight

Color _typeColor(MealType t) {
  switch (t) {
    case MealType.breakfast:
      return const Color(0xFFE6BC6A);
    case MealType.lunch:
      return const Color(0xFF4CC38A);
    case MealType.dinner:
      return const Color(0xFF6C9BEF);
    case MealType.snack:
      return const Color(0xFFB59AE8);
  }
}

/// Position along the timeline from 0.0 (5 AM) to 1.0 (midnight).
double _frac(int minutes) {
  final m = minutes.clamp(_timelineStart, _timelineEnd).toInt();
  return (m - _timelineStart) / (_timelineEnd - _timelineStart);
}

const _longGapHours = 6;
const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _fmtGap(Duration d) => '${d.inHours}h ${d.inMinutes % 60}m';
String _hourLabel(int h) => '${h > 12 ? h - 12 : h} PM';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: appChanges,
          builder: (context, _) {
            final box = Hive.box('meals');
            final cutoff = DateTime.now().subtract(const Duration(days: 7));
            final meals = box.values
                .map((m) => MealLog.fromMap(m as Map))
                .where((m) => m.time.isAfter(cutoff))
                .toList();

            int count(Rating r) => meals.where((m) => m.rating == r).length;
            final good = count(Rating.good);
            final okay = count(Rating.okay);
            final bad = count(Rating.bad);

            final lateCount = meals.where((m) => m.isLate).length;
            final smart = smartInsights();
            final today = DateTime.now();
            final week = [
              for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i)),
            ];

            // Count missed main meals over the week (same rule as the timeline chart)
            const defaultTimes = {
              MealType.breakfast: 8 * 60,
              MealType.lunch: 13 * 60,
              MealType.dinner: 19 * 60,
            };
            final missedCount = {
              MealType.breakfast: 0,
              MealType.lunch: 0,
              MealType.dinner: 0,
            };
            final nowMin = today.hour * 60 + today.minute;
            for (final d in week) {
              final dayMeals = meals.where((m) => _sameDay(m.time, d)).toList();
              if (dayMeals.isEmpty) continue; // no data, not "missed"
              final isToday = _sameDay(d, today);
              for (final t in missedCount.keys) {
                if (dayMeals.any((m) => m.type == t)) continue;
                final at = typicalMinutes(t, forDay: d) ?? defaultTimes[t]!;
                if (!isToday || nowMin > at + 120) {
                  missedCount[t] = missedCount[t]! + 1;
                }
              }
            }
            final missedParts = [
              for (final e in missedCount.entries)
                if (e.value > 0)
                  '${e.key.name} on ${e.value} day${e.value == 1 ? '' : 's'}',
            ];

            // 0 = no data, 1 = on schedule, 2 = off schedule
            final status = <int>[];
            for (final d in week) {
              final day = meals.where((m) => _sameDay(m.time, d)).toList();
              if (day.isEmpty) {
                status.add(0);
                continue;
              }
              final types = day.map((m) => m.type).toSet();
              final complete = types.containsAll([
                MealType.breakfast,
                MealType.lunch,
                MealType.dinner,
              ]);
              final hasLate = day.any((m) => m.isLate);
              if (complete && !hasLate) {
                status.add(1);
              } else if (hasLate || !_sameDay(d, today)) {
                status.add(2);
              } else {
                status.add(0); // today, still in progress
              }
            }
            final onSchedule = status.where((s) => s == 1).length;
            final tracked = status.where((s) => s != 0).length;

            // Longest gap between two meals on the same day
            Duration? longest;
            var longestLabel = '';
            for (final d in week) {
              final day = meals.where((m) => _sameDay(m.time, d)).toList()
                ..sort((a, b) => a.time.compareTo(b.time));
              for (var i = 1; i < day.length; i++) {
                final gap = day[i].time.difference(day[i - 1].time);
                if (longest == null || gap > longest) {
                  longest = gap;
                  longestLabel =
                      '${day[i - 1].type.name} and ${day[i].type.name} on ${_dayNames[d.weekday - 1]}';
                }
              }
            }
            final longGap = longest != null && longest.inHours >= _longGapHours;

            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Last 7 days',
                            style: TextStyle(
                              color: context.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Insights',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const RefreshButton(),
                  ],
                ),
                const SizedBox(height: 20),
                if (meals.isEmpty)
                  Text(
                    'Log a few meals and your insights will show up here.',
                    style: TextStyle(color: context.muted),
                  ),
                if (meals.isNotEmpty) ...[
                  _card(
                    context,
                    'Eating rhythm',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              tracked == 0 ? '–' : '$onSchedule of $tracked',
                              style: TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.w800,
                                color: context.accentText,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'days on schedule',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: context.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (var i = 0; i < week.length; i++)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: status[i] == 1
                                              ? green
                                              : status[i] == 2
                                              ? _amber
                                              : context.muted.withValues(
                                                  alpha: 0.3,
                                                ),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _dayLetters[week[i].weekday - 1],
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: context.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Green: all three meals, nothing after ${_hourLabel(lateHour)}. Amber: missed one or ate late. Grey: no data.',
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _card(
                    context,
                    'When you ate',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _timeline(context, week, meals, today),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            _legendItem(
                              context,
                              _typeColor(MealType.breakfast),
                              'Breakfast',
                            ),
                            _legendItem(
                              context,
                              _typeColor(MealType.lunch),
                              'Lunch',
                            ),
                            _legendItem(
                              context,
                              _typeColor(MealType.dinner),
                              'Dinner',
                            ),
                            _legendItem(
                              context,
                              _typeColor(MealType.snack),
                              'Snack',
                            ),
                            _legendItem(
                              context,
                              _redish,
                              'Missed Meal',
                              ring: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '5 AM to midnight. Red outline: late-night meal. Red ring: missed meal.',
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _card(
                    context,
                    'How your meals felt',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: Row(
                            children: [
                              if (good > 0)
                                Expanded(
                                  flex: good,
                                  child: Container(height: 14, color: green),
                                ),
                              if (okay > 0)
                                Expanded(
                                  flex: okay,
                                  child: Container(height: 14, color: _amber),
                                ),
                              if (bad > 0)
                                Expanded(
                                  flex: bad,
                                  child: Container(height: 14, color: _redish),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Good $good',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Okay $okay',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Bad $bad',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Smart insights',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (smart.isEmpty)
                    _tile(
                      context,
                      'Still learning',
                      'Smart insights show up after about two weeks of meals.',
                    ),
                  for (final s in smart) _tile(context, s.title, s.body),
                  const SizedBox(height: 10),
                  const Text(
                    'Worth a look',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (missedParts.isNotEmpty)
                    _tile(
                      context,
                      'Missed meals',
                      'Missed ${missedParts.join(', ')}.',
                    ),
                  if (lateCount > 0)
                    _tile(
                      context,
                      'Late-night meals',
                      '$lateCount meal${lateCount == 1 ? '' : 's'} logged after ${_hourLabel(lateHour)}.',
                    ),
                  if (longGap)
                    _tile(
                      context,
                      'Long gap between meals',
                      '${_fmtGap(longest)} between $longestLabel',
                    ),
                  if (missedParts.isEmpty && lateCount == 0 && !longGap)
                    _tile(
                      context,
                      'Nothing to flag',
                      'Your week looks steady so far.',
                    ),
                ],
                const SizedBox(height: 24),
                TextButton(
                  onPressed: scheduleTest,
                  child: const Text('Remind in 1 min'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _legendItem(
    BuildContext context,
    Color color,
    String label, {
    bool ring = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ring ? null : color,
            border: ring ? Border.all(color: color, width: 2) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12, color: context.muted)),
      ],
    );
  }

  Widget _timeline(
    BuildContext context,
    List<DateTime> week,
    List<MealLog> meals,
    DateTime now,
  ) {
    const labelW = 22.0;
    const rowH = 34.0;
    const dot = 14.0;
    const defaults = {
      MealType.breakfast: 8 * 60,
      MealType.lunch: 13 * 60,
      MealType.dinner: 19 * 60,
    };
    int target(MealType t, DateTime d) =>
        typicalMinutes(t, forDay: d) ?? defaults[t]!;
    final nowMin = now.hour * 60 + now.minute;

    return LayoutBuilder(
      builder: (context, c) {
        final trackW = c.maxWidth - labelW;
        double x(int minutes) => _frac(minutes) * trackW;

        Widget axisLabel(String text, int minutes) {
          final left = (labelW + x(minutes) - 18)
              .clamp(0.0, c.maxWidth - 36.0)
              .toDouble();
          return Positioned(
            left: left,
            width: 36,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: context.muted),
            ),
          );
        }

        Widget row(DateTime d) {
          final dayMeals = meals.where((m) => _sameDay(m.time, d)).toList();
          final isToday = _sameDay(d, now);
          // Times (minutes) where a main meal was missed on this day
          final missed = <int>[];
          if (dayMeals.isNotEmpty) {
            for (final t in [
              MealType.breakfast,
              MealType.lunch,
              MealType.dinner,
            ]) {
              if (dayMeals.any((m) => m.type == t)) continue;
              final at = target(t, d);
              if (!isToday || nowMin > at + 120) missed.add(at);
            }
          }

          return SizedBox(
            height: rowH,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: labelW,
                  child: Center(
                    child: Text(
                      _dayLetters[d.weekday - 1],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.muted,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: labelW,
                  right: 0,
                  top: rowH / 2 - 2,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.muted.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                for (final at in missed)
                  Positioned(
                    left: labelW + x(at) - dot / 2,
                    top: rowH / 2 - dot / 2,
                    child: Container(
                      width: dot,
                      height: dot,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _redish, width: 2),
                      ),
                    ),
                  ),
                for (final m in dayMeals)
                  Positioned(
                    left:
                        labelW + x(m.time.hour * 60 + m.time.minute) - dot / 2,
                    top: rowH / 2 - dot / 2,
                    child: Container(
                      width: dot,
                      height: dot,
                      decoration: BoxDecoration(
                        color: _typeColor(m.type),
                        shape: BoxShape.circle,
                        border: m.isLate
                            ? Border.all(color: _redish, width: 2)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        return Column(
          children: [
            SizedBox(
              height: 18,
              width: c.maxWidth,
              child: Stack(
                children: [
                  axisLabel('6 AM', 6 * 60),
                  axisLabel('12 PM', 12 * 60),
                  axisLabel('6 PM', 18 * 60),
                  axisLabel('12 AM', 24 * 60),
                ],
              ),
            ),
            Stack(
              children: [
                for (final t in [6 * 60, 12 * 60, 18 * 60])
                  Positioned(
                    left: labelW + x(t),
                    top: 0,
                    bottom: 0,
                    width: 1,
                    child: ColoredBox(
                      color: context.muted.withValues(alpha: 0.15),
                    ),
                  ),
                Column(children: [for (final d in week) row(d)]),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _card(BuildContext context, String title, Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );

  Widget _tile(BuildContext context, String title, String body) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(body, style: TextStyle(fontSize: 14, color: context.muted)),
      ],
    ),
  );
}
