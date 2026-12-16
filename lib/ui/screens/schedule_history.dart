import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../state/providers.dart';
import '../shared.dart';
import 'dashboard.dart';
import 'medicines.dart';

class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});
  @override
  Widget build(BuildContext context) =>
      const _ScheduleScreen(standalone: false);
}

class ScheduleDetailPage extends StatelessWidget {
  const ScheduleDetailPage({super.key, this.initialDay});
  final DateTime? initialDay;
  @override
  Widget build(BuildContext context) =>
      _ScheduleScreen(standalone: true, initialDay: initialDay);
}

class _ScheduleScreen extends ConsumerStatefulWidget {
  const _ScheduleScreen({required this.standalone, this.initialDay});
  final bool standalone;
  final DateTime? initialDay;
  @override
  ConsumerState<_ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<_ScheduleScreen> {
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    final initialDay = widget.initialDay ?? DateTime.now();
    _day = DateTime(initialDay.year, initialDay.month, initialDay.day);
  }

  @override
  Widget build(BuildContext context) {
    final refresh = ref.watch(refreshProvider);
    final member = ref.watch(selectedMemberProvider);
    final future = ref
        .read(databaseProvider)
        .scheduleForDay(_day, memberId: member);
    return Scaffold(
      appBar: widget.standalone
          ? AppBar(title: Text(S.t(context, 'medicationSchedule')))
          : AppBar(
              title: Text(S.t(context, 'schedule')),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 18),
                  child: MemberPicker(compact: true),
                ),
              ],
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 25),
              children: [
                _DayPicker(
                  day: _day,
                  onChanged: (v) => setState(() => _day = v),
                ),
                const SizedBox(height: 12),
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer
                      .withValues(alpha: .45),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.health_and_safety_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            S.t(context, 'medicalSafety'),
                            style: const TextStyle(fontSize: 12, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SectionTitle(S.t(context, 'scheduledDoses')),
                FutureBuilder<List<Map<String, Object?>>>(
                  key: ValueKey('$refresh-$member-${_day.toIso8601String()}'),
                  future: future,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final entries = snapshot.data!;
                    if (entries.isEmpty) {
                      return EmptyPanel(
                        icon: Icons.event_available_outlined,
                        title: S.t(context, 'nothingScheduled'),
                        subtitle: S.t(context, 'nothingScheduledDescription'),
                        action: S.t(context, 'addMedicine'),
                        onTap: () =>
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MedicineFormPage(),
                              ),
                            ).then(
                              (_) =>
                                  ref.read(refreshProvider.notifier).refresh(),
                            ),
                      );
                    }
                    final grouped = <String, List<Map<String, Object?>>>{};
                    for (final item in entries) {
                      final hour = DateTime.parse(
                        item['scheduled_at'] as String,
                      ).hour;
                      final label = S.t(
                        context,
                        hour < 12
                            ? 'morning'
                            : hour < 17
                            ? 'afternoon'
                            : 'evening',
                      );
                      grouped.putIfAbsent(label, () => []).add(item);
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final group in grouped.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 14, bottom: 10),
                            child: Text(
                              group.key,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                            ),
                          ),
                          ...group.value.map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.cardStack,
                              ),
                              child: MedicationOccurrenceCard(entry: entry),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayPicker extends StatelessWidget {
  const _DayPicker({required this.day, required this.onChanged});
  final DateTime day;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) {
    final base = DateTime(day.year, day.month, day.day);
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: () => onChanged(base.subtract(const Duration(days: 1))),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: day,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (d != null) onChanged(d);
            },
            child: Column(
              children: [
                Text(
                  localizedDateFormat(context, 'EEEE').format(day),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  localizedDateFormat(context, 'd MMMM yyyy').format(day),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton.filledTonal(
          onPressed: () => onChanged(base.add(const Duration(days: 1))),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});
  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  String _period = 'weekly';
  DateTime _focus = DateTime.now();
  int? _medicineId;
  String _search = '';
  final _searchController = TextEditingController();
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  (DateTime, DateTime) _range() {
    final d = DateTime(_focus.year, _focus.month, _focus.day);
    if (_period == 'daily') return (d, d.add(const Duration(days: 1)));
    if (_period == 'monthly') {
      return (DateTime(d.year, d.month), DateTime(d.year, d.month + 1));
    }
    final start = d.subtract(Duration(days: d.weekday - 1));
    return (start, start.add(const Duration(days: 7)));
  }

  String _rangeLabel(BuildContext context) {
    final (from, to) = _range();
    if (_period == 'daily') {
      return localizedDateFormat(context, 'EEE, d MMM').format(from);
    }
    if (_period == 'monthly') {
      return localizedDateFormat(context, 'MMMM yyyy').format(from);
    }
    return '${localizedDateFormat(context, 'd MMM').format(from)} – ${localizedDateFormat(context, 'd MMM').format(to.subtract(const Duration(days: 1)))}';
  }

  @override
  Widget build(BuildContext context) {
    final refresh = ref.watch(refreshProvider);
    final memberId = ref.watch(selectedMemberProvider);
    final medicines = ref.watch(medicinesProvider);
    final (from, to) = _range();
    final historyFuture = ref
        .read(databaseProvider)
        .history(
          from: from,
          to: to,
          memberId: memberId,
          medicineId: _medicineId,
          search: _search,
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, 'history')),
        actions: [
          IconButton(
            onPressed: () => _export(context),
            tooltip: S.t(context, 'exportCsv'),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 14),
            child: MemberPicker(compact: true),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'daily',
                      label: Text(S.t(context, 'daily')),
                    ),
                    ButtonSegment(
                      value: 'weekly',
                      label: Text(S.t(context, 'weekly')),
                    ),
                    ButtonSegment(
                      value: 'monthly',
                      label: Text(S.t(context, 'monthly')),
                    ),
                  ],
                  selected: {_period},
                  onSelectionChanged: (v) => setState(() => _period = v.first),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => setState(() => _focus = _move(-1)),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          _rangeLabel(context),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _focus = _move(1)),
                      icon: const Icon(Icons.chevron_right),
                    ),
                    IconButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _focus,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (d != null) setState(() => _focus = d);
                      },
                      icon: const Icon(Icons.calendar_month_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: S.t(context, 'search'),
                    suffixIcon: _search.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _search = '');
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                medicines.when(
                  data: (list) => DropdownButtonFormField<int?>(
                    initialValue: _medicineId,
                    decoration: InputDecoration(
                      labelText: S.t(context, 'filterByMedicine'),
                    ),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(S.t(context, 'all')),
                      ),
                      ...list.map(
                        (m) => DropdownMenuItem<int?>(
                          value: m['id'] as int,
                          child: Text(m['name'] as String),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _medicineId = v),
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 12),
                FutureBuilder<List<Map<String, Object?>>>(
                  key: ValueKey(
                    '$refresh-$memberId-$_medicineId-$_search-${from.toIso8601String()}',
                  ),
                  future: historyFuture,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final entries = snapshot.data!;
                    final taken = entries
                        .where((e) => e['status'] == 'taken')
                        .length;
                    final expected = entries
                        .where((e) => e['status'] != 'upcoming')
                        .length;
                    final adherence = expected == 0
                        ? 0
                        : (taken * 100 / expected).round();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${entries.length} ${S.t(context, 'scheduledRecords')}',
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$adherence% ${S.t(context, 'adherence')}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (entries.isEmpty)
                          EmptyPanel(
                            icon: Icons.history_rounded,
                            title: S.t(context, 'noHistory'),
                            subtitle: S.t(context, 'recordsAppearAfter'),
                          )
                        else
                          ...entries.map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.cardStack,
                              ),
                              child: _HistoryRow(entry: entry),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  DateTime _move(int delta) {
    if (_period == 'daily') return _focus.add(Duration(days: delta));
    if (_period == 'monthly') {
      return DateTime(_focus.year, _focus.month + delta, 1);
    }
    return _focus.add(Duration(days: delta * 7));
  }

  Future<void> _export(BuildContext context) async {
    final subject = S.t(context, 'medicineHistoryCsv');
    final (from, to) = _range();
    final rows = await ref
        .read(databaseProvider)
        .history(
          from: from,
          to: to,
          memberId: ref.read(selectedMemberProvider),
          medicineId: _medicineId,
          search: _search,
        );
    if (rows.isEmpty) {
      if (context.mounted) {
        showMessage(context, S.t(context, 'noRecordsToExport'));
      }
      return;
    }
    final data = StringBuffer(
      'Date,Medicine,Family member,Scheduled time,Actual intake time,Dose,Status\n',
    );
    String cell(Object? value) =>
        '"${(value?.toString() ?? '').replaceAll('"', '""')}"';
    for (final row in rows) {
      final scheduled = DateTime.parse(row['scheduled_at'] as String);
      final actual = row['actual_at'] == null
          ? ''
          : DateFormat('yyyy-MM-dd HH:mm')
                .format(DateTime.parse(row['actual_at'] as String));
      data.writeln(
        [
          cell(DateFormat('yyyy-MM-dd HH:mm').format(scheduled)),
          cell(row['medicine_name']),
          cell(row['member_name']),
          cell(DateFormat('HH:mm').format(scheduled)),
          cell(actual),
          cell('${row['dose']} ${row['unit']}'),
          cell(row['status']),
        ].join(','),
      );
    }
    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}/medicine-history-${DateTime.now().millisecondsSinceEpoch}.csv',
    );
    await file.writeAsString(data.toString(), flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: subject),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});
  final Map<String, Object?> entry;
  @override
  Widget build(BuildContext context) {
    final scheduled = DateTime.parse(entry['scheduled_at'] as String);
    final actual = entry['actual_at'] as String?;
    final recordedAt = actual == null ? null : DateTime.tryParse(actual);
    final wasTakenLate =
        entry['status'] == 'taken' &&
        recordedAt != null &&
        recordedAt.isAfter(scheduled);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary
                    .withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.medication_outlined,
                color: Theme.of(context).colorScheme.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry['medicine_name'] as String,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${entry['member_name']}  ·  ${localizedDateFormat(context, 'd MMM, h:mm a').format(scheduled)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (actual != null)
                    Text(
                      '${S.t(context, 'recordedAt')} ${localizedDateFormat(context, 'h:mm a').format(DateTime.parse(actual))}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  Text(
                    '${entry['dose']} ${entry['unit']}${(entry['strength'] as String).isEmpty ? '' : ' · ${entry['strength']}'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            StatusBadge(
              entry['status'] as String,
              label: wasTakenLate ? S.t(context, 'takenLate') : null,
            ),
          ],
        ),
      ),
    );
  }
}
