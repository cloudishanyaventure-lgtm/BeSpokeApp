import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Shared read-only view for both customer schedules (same DTO shape).
/// A null schedule is the documented 404: the studio hasn't published one.
class ScheduleScreen extends StatefulWidget {
  final bool execution;
  final int leadId;
  final DateTime? targetDate;
  final Future<CustomerSchedule?> Function()? load;
  const ScheduleScreen({
    super.key,
    required this.execution,
    required this.leadId,
    this.targetDate,
    this.load,
  });

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

/// Date-only values stay calendar dates — no timezone shift.
DateTime? calendarDate(String? s) {
  if (s == null || s.length < 10) return null;
  final p = s.substring(0, 10).split('-').map(int.tryParse).toList();
  if (p.length != 3 || p.contains(null)) return null;
  return DateTime(p[0]!, p[1]!, p[2]!);
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late Future<CustomerSchedule?> _future = _load();

  Future<CustomerSchedule?> _load() =>
      widget.load?.call() ??
      Api.schedule(execution: widget.execution, leadId: widget.leadId);

  @override
  Widget build(BuildContext context) {
    final title = widget.execution ? 'Project schedule' : 'Drawing schedule';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder<CustomerSchedule?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingView(message: 'Loading schedule');
          }
          if (snap.hasError) {
            return ErrorView(
              userMessage(snap.error),
              onRetry: () => setState(() { _future = _load(); }),
            );
          }
          final schedule = snap.data;
          if (schedule == null) {
            return const EmptyState(
              icon: Icons.event_note_outlined,
              title: 'Coming soon',
              message:
                  'Your studio will publish this schedule once it is approved.',
            );
          }
          final items = [...schedule.items]
            ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
          final done = schedule.completed;
          final end = widget.execution
              ? (widget.targetDate ?? calendarDate(schedule.endDate))
              : calendarDate(schedule.endDate);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              SectionCard(
                tinted: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MicroLabel(widget.execution ? 'Handover' : 'Delivered'),
                          const SizedBox(height: 6),
                          Text(
                            widget.execution
                                ? (end == null ? '—' : formatDate(end))
                                : '$done/${items.length}',
                            style: display(24),
                          ),
                        ],
                      ),
                    ),
                    if (items.isNotEmpty)
                      SizedBox(
                        height: 56,
                        width: 56,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: done / items.length),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => CircularProgressIndicator(
                            value: v,
                            strokeWidth: 5,
                            color: terra,
                            backgroundColor: surface,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (items.isEmpty)
                const EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'No items yet',
                  message: 'The approved schedule has no items listed.',
                )
              else
                for (final item in items) _ScheduleRow(item),
            ],
          );
        },
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  final ScheduleItem item;
  const _ScheduleRow(this.item);

  @override
  Widget build(BuildContext context) {
    final start = calendarDate(item.startDate);
    final end = calendarDate(item.endDate);
    final done = item.status == 'COMPLETED';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(border: Border(bottom: hairline)),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 20,
            color: done ? good : inkFaint,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (item.section != null) statusLabel(item.section!),
                    if (item.label.isNotEmpty) item.label,
                  ].join(' · '),
                  style: bodyText(14, color: ink, weight: FontWeight.w500),
                ),
                if (start != null || end != null)
                  Text(
                    [formatDay(start), formatDay(end)]
                        .where((s) => s.isNotEmpty)
                        .join(' – '),
                    style: bodyText(12, color: inkFaint),
                  ),
              ],
            ),
          ),
          StatusPill(item.status),
        ],
      ),
    );
  }
}
