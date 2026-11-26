import 'package:flutter/material.dart';

import '../../../../../../core/utils/doctor_schedule.dart';
import '../../../../data/model/doctor_model.dart';

/// A doctor's week at a glance (cycle 5 item 8): Saturday → Friday, one coloured
/// block per shift, one colour per branch. Read-only, built from `branches[]`.
class WeekOverview extends StatelessWidget {
  const WeekOverview({super.key, required this.entries});

  final List<BranchElement>? entries;

  static const _palette = [
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFF43F5E),
    Color(0xFF14B8A6),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final schedules = groupByBranch(entries);
    if (schedules.isEmpty) return const SizedBox.shrink();
    final colorOf = {
      for (var i = 0; i < schedules.length; i++)
        schedules[i].branchId: _palette[i % _palette.length],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final day in kWeekDays)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    dayLabel(day).substring(0, 3),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                Expanded(
                  child: Builder(builder: (context) {
                    final blocks = [
                      for (final s in schedules)
                        for (final shift in s.week[day]!)
                          (shift: shift, branchId: s.branchId, name: s.branch?.name ?? 'Branch'),
                    ]..sort((a, b) =>
                        (toMinutes(a.shift.from) ?? 0).compareTo(toMinutes(b.shift.from) ?? 0));
                    if (blocks.isEmpty) {
                      return Text('Off',
                          style: TextStyle(
                              fontSize: 12,
                              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.5)));
                    }
                    return Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final b in blocks)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: colorOf[b.branchId]!.withValues(alpha: 0.15),
                              border: Border.all(color: colorOf[b.branchId]!.withValues(alpha: 0.6)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('${b.shift.from}–${b.shift.to} · ${b.name}',
                                style: const TextStyle(fontSize: 12)),
                          ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (final s in schedules)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, color: colorOf[s.branchId]),
                const SizedBox(width: 4),
                Text(s.branch?.name ?? 'Branch', style: const TextStyle(fontSize: 12)),
              ]),
          ],
        ),
      ],
    );
  }
}
