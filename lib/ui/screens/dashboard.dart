import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../shared.dart';
import 'bmi.dart';
import 'health_features.dart';
import 'medicines.dart';
import 'profile_tools.dart';
import 'schedule_history.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage>
    with WidgetsBindingObserver {
  late DateTime _selectedDay;
  late DateTime _knownToday;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now();
    _knownToday = DateUtils.dateOnly(now);
    _selectedDay = _knownToday;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final today = DateUtils.dateOnly(DateTime.now());
    if (DateUtils.isSameDay(today, _knownToday)) return;
    final selectionFollowedToday = DateUtils.isSameDay(
      _selectedDay,
      _knownToday,
    );
    _knownToday = today;
    setState(() {
      if (selectionFollowedToday) _selectedDay = today;
    });
    ref.read(refreshProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final schedule = ref.watch(dailyScheduleProvider(_selectedDay));
    final members = ref.watch(familyMembersProvider);
    final medicines = ref.watch(medicinesProvider);
    final needsSetup = medicines.when(
      data: (items) => items.isEmpty,
      loading: () => false,
      error: (_, _) => false,
    );
    final selected = ref.watch(selectedMemberProvider);
    final now = DateTime.now();
    final greeting = now.hour < 12
        ? S.t(context, 'goodMorning')
        : now.hour < 17
        ? S.t(context, 'goodAfternoon')
        : S.t(context, 'goodEvening');
    final date = localizedDateFormat(context, 'EEEE, d MMMM').format(now);
    final languageCode = Localizations.localeOf(context).languageCode;
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: RefreshIndicator(
              onRefresh: () async {
                await ref.read(databaseProvider).ensureOccurrences();
                ref.read(refreshProvider.notifier).refresh();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              greeting,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    fontFamily: 'TiltNeon',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 21,
                                    letterSpacing: -.2,
                                  ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              date,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tooltip(
                        message: S.t(context, 'language'),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: OutlinedButton(
                            onPressed: () => _saveDashboardSetting(
                              'locale',
                              languageCode == 'hi' ? 'en' : 'hi',
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(40, 40),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              side: BorderSide(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant
                                    .withValues(alpha: .7),
                              ),
                              shape: const CircleBorder(),
                            ),
                            child: Text(
                              languageCode.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton.filledTonal(
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 40,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: S.t(context, isLight ? 'dark' : 'light'),
                        onPressed: () => _saveDashboardSetting(
                          'theme',
                          isLight ? 'dark' : 'light',
                        ),
                        icon: Icon(
                          isLight
                              ? Icons.dark_mode_outlined
                              : Icons.light_mode_outlined,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton.filledTonal(
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 40,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotificationSettingsPage(),
                          ),
                        ),
                        tooltip: S.t(context, 'notificationSettings'),
                        icon: const Icon(Icons.notifications_none_rounded),
                      ),
                      const SizedBox(width: 6),
                      members.when(
                        data: (items) => items.isEmpty
                            ? const CircleAvatar(child: Icon(Icons.person))
                            : avatarFor(
                                items.firstWhere(
                                  (m) => m['id'] == selected,
                                  orElse: () => items.first,
                                ),
                                radius: 20,
                                tint: Theme.of(context).colorScheme.primary,
                              ),
                        loading: () =>
                            const CircleAvatar(child: Icon(Icons.person)),
                        error: (error, stack) =>
                            const CircleAvatar(child: Icon(Icons.person)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const _ReminderStatus(),
                  Row(
                    children: [
                      Flexible(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant
                                  .withValues(alpha: .55),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              12,
                              2,
                              4,
                              2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.people_alt_outlined,
                                  size: 17,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  S.t(context, 'viewing'),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Flexible(
                                  child: MemberPicker(compact: true),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLow,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.offline_pin_outlined,
                              size: 15,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              S.t(context, 'offline'),
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _WeekStrip(
                    selectedDay: _selectedDay,
                    onSelected: (day) => setState(() => _selectedDay = day),
                  ),
                  const SizedBox(height: 12),
                  schedule.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => EmptyPanel(
                      icon: Icons.sync_problem_outlined,
                      title: S.t(context, 'scheduleUnavailable'),
                      subtitle: '$e',
                    ),
                    data: (entries) {
                      final taken = entries
                          .where((e) => e['status'] == 'taken')
                          .length;
                      final upcoming = entries
                          .where(
                            (e) =>
                                e['status'] == 'upcoming' ||
                                e['status'] == 'snoozed',
                          )
                          .length;
                      final missed = entries
                          .where((e) => e['status'] == 'missed')
                          .length;
                      final skipped = entries
                          .where((e) => e['status'] == 'skipped')
                          .length;
                      final isToday = DateUtils.isSameDay(_selectedDay, now);
                      final nextDose = isToday
                          ? _nextPendingDose(entries)
                          : null;
                      final remainingEntries = nextDose == null
                          ? entries
                          : entries
                                .where((entry) => entry['id'] != nextDose['id'])
                                .toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (needsSetup) ...[
                            const SizedBox(height: 12),
                            const _GettingStartedCard(),
                          ],
                          if (entries.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            _DoseRingCard(
                              title: isToday
                                  ? S.t(context, 'todayAtGlance')
                                  : localizedDateFormat(
                                      context,
                                      'EEEE, d MMMM',
                                    ).format(_selectedDay),
                              total: entries.length,
                              taken: taken,
                              upcoming: upcoming,
                              missed: missed,
                              skipped: skipped,
                              nextDose: nextDose,
                            ),
                          ],
                          if (isToday) ...[
                            _MedicineStockAlerts(medicines: medicines),
                          ],
                          if (!needsSetup) ...[
                            SectionTitle(
                              isToday && nextDose != null
                                  ? S.t(context, 'moreDosesToday')
                                  : isToday
                                  ? S.t(context, 'todayMedicines')
                                  : localizedDateFormat(
                                      context,
                                      'EEEE, d MMMM',
                                    ).format(_selectedDay),
                              action: S.t(context, 'viewAll'),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ScheduleDetailPage(
                                    initialDay: _selectedDay,
                                  ),
                                ),
                              ),
                            ),
                            if (entries.isEmpty)
                              EmptyPanel(
                                icon: Icons.medication_outlined,
                                title: S.t(context, 'noDosesScheduled'),
                                subtitle: S.t(context, 'noDosesScheduledHint'),
                              )
                            else if (remainingEntries.isEmpty &&
                                nextDose != null)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.cardStack,
                                ),
                                child: Text(
                                  S.t(context, 'noMoreDosesToday'),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              )
                            else
                              ...remainingEntries.map(
                                (entry) => Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.cardStack,
                                  ),
                                  child: MedicationOccurrenceCard(entry: entry),
                                ),
                              ),
                          ],
                          if ((members.value?.length ?? 0) > 1) ...[
                            const SizedBox(height: 8),
                            _FamilyProgress(
                              members: members.value!,
                              selectedDay: _selectedDay,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.cardStack),
                          _MyHealthHubShortcut(onOpenHub: _openMyHealth),
                          if (isToday) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                2,
                                AppSpacing.sectionTop,
                                2,
                                AppSpacing.sectionBottom,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      S.t(context, 'dailyWellness'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const WaterReminderPage(),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.tune_rounded,
                                      size: 17,
                                    ),
                                    label: Text(S.t(context, 'waterGoal')),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _WaterCard(
                              memberId: selected,
                              fallbackMembers: members.value ?? const [],
                            ),
                            const SizedBox(height: AppSpacing.cardStack),
                            BmiCard(
                              memberId: selected,
                              fallbackMembers: members.value ?? const [],
                              compact: true,
                            ),
                            const SizedBox(height: AppSpacing.cardStack),
                            EnabledHealthFeatureWidgets(
                              onViewAll: _openMyHealth,
                            ),
                          ],
                          const SizedBox(height: 14),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      S.t(context, 'medicalSafety'),
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                        height: 1.4,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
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
      ),
    );
  }

  Future<void> _saveDashboardSetting(String key, String value) async {
    try {
      await ref.read(databaseProvider).saveSetting(key, value);
      if (mounted) ref.read(refreshProvider.notifier).refresh();
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'settingsSaveFailed'));
    }
  }

  void _openMyHealth() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const MyHealthHubPage()),
    );
  }
}

class _MyHealthHubShortcut extends ConsumerStatefulWidget {
  const _MyHealthHubShortcut({required this.onOpenHub});

  final VoidCallback onOpenHub;

  @override
  ConsumerState<_MyHealthHubShortcut> createState() =>
      _MyHealthHubShortcutState();
}

class _MyHealthHubShortcutState extends ConsumerState<_MyHealthHubShortcut> {
  late Future<int> _enabledFeatureCount;

  @override
  void initState() {
    super.initState();
    _enabledFeatureCount = _loadEnabledFeatureCount();
  }

  Future<int> _loadEnabledFeatureCount() async {
    final settings = await ref.read(databaseProvider).healthFeatureSettings();
    return healthFeatures
        .where((feature) => !feature.core && settings[feature.key] == true)
        .length;
  }

  void _reload() {
    if (mounted) {
      setState(() => _enabledFeatureCount = _loadEnabledFeatureCount());
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(refreshProvider, (_, _) => _reload());
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<int>(
      future: _enabledFeatureCount,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.sync_problem_rounded),
              title: Text(S.t(context, 'errorLoadingRecords')),
              trailing: IconButton(
                tooltip: S.t(context, 'retry'),
                onPressed: _reload,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          );
        }

        final enabledCount = snapshot.data!;
        final hasEnabledFeature = enabledCount > 0;
        if (!hasEnabledFeature) return const SizedBox.shrink();
        final categories = <(String, IconData)>[
          ('wellnessTab', Icons.spa_rounded),
          ('healthTab', Icons.monitor_heart_rounded),
          ('recordsTab', Icons.folder_copy_rounded),
          ('familyTab', Icons.groups_rounded),
        ];

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        Icons.health_and_safety_rounded,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.t(context, 'myHealth'),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            S
                                .t(context, 'myHealthShortcutEnabled')
                                .replaceFirst('{count}', '$enabledCount'),
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final category in categories) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                category.$2,
                                size: 15,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                S.t(context, category.$1),
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: widget.onOpenHub,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(S.t(context, 'openMyHealth')),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class MyHealthHubPage extends ConsumerStatefulWidget {
  const MyHealthHubPage({super.key});

  @override
  ConsumerState<MyHealthHubPage> createState() => _MyHealthHubPageState();
}

class _MyHealthHubPageState extends ConsumerState<MyHealthHubPage> {
  static const _categories = <(String, String, IconData)>[
    ('all', 'all', Icons.grid_view_rounded),
    ('wellness', 'wellnessTab', Icons.spa_rounded),
    ('health', 'healthTab', Icons.monitor_heart_rounded),
    ('records', 'recordsTab', Icons.folder_copy_rounded),
    ('family', 'familyTab', Icons.groups_rounded),
  ];

  String _category = 'all';

  @override
  Widget build(BuildContext context) {
    final memberId = ref.watch(selectedMemberProvider);
    final members = ref.watch(familyMembersProvider).value ?? const [];
    final scheme = Theme.of(context).colorScheme;
    final showWellness = _category == 'all' || _category == 'wellness';

    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, 'myHealth')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: MemberPicker(includeAll: false, compact: true),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Text(
                  S.t(context, 'myHealthSubtitle'),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final item in _categories) ...[
                        ChoiceChip(
                          avatar: Icon(item.$3, size: 17),
                          label: Text(S.t(context, item.$2)),
                          selected: _category == item.$1,
                          onSelected: (_) =>
                              setState(() => _category = item.$1),
                          selectedColor: scheme.primary,
                          labelStyle: TextStyle(
                            color: _category == item.$1
                                ? scheme.onPrimary
                                : scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                          showCheckmark: false,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (showWellness) ...[
                  Text(
                    S.t(context, 'dailyWellness'),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  _WaterCard(memberId: memberId, fallbackMembers: members),
                  const SizedBox(height: AppSpacing.cardStack),
                  BmiCard(
                    memberId: memberId,
                    fallbackMembers: members,
                    compact: true,
                  ),
                  const SizedBox(height: AppSpacing.cardStack),
                ] else ...[
                  Text(
                    S.t(
                      context,
                      _categories.firstWhere((item) => item.$1 == _category).$2,
                    ),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                ],
                EnabledHealthFeatureWidgets(
                  categoryFilter: _category,
                  showDashboardSections: false,
                  onViewAll: _openFeatureCatalog,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openFeatureCatalog() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const HealthFeatureListPage()),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.selectedDay, required this.onSelected});

  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final first = selectedDay.subtract(Duration(days: selectedDay.weekday - 1));
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Row(
          children: List.generate(7, (index) {
            final day = first.add(Duration(days: index));
            final isSelected = day == selectedDay;
            final isToday = day == todayKey;
            final textColor = isSelected
                ? (isLight ? Colors.white : neonLime)
                : Theme.of(context).colorScheme.onSurface;
            final dateLabel = localizedDateFormat(
              context,
              'EEEE, d MMMM',
            ).format(day);
            return Expanded(
              child: Semantics(
                button: true,
                selected: isSelected,
                label: dateLabel,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => onSelected(day),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 67,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isLight
                                  ? brand
                                  : Theme.of(context)
                                        .colorScheme
                                        .primaryContainer)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                        border: isSelected && !isLight
                            ? Border.all(color: neonMint.withValues(alpha: .2))
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            localizedDateFormat(context, 'E').format(day),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 10,
                              color: textColor.withValues(
                                alpha: isSelected ? .84 : .65,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${day.day}',
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isToday ? lemon : Colors.transparent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _DoseRingCard extends ConsumerWidget {
  const _DoseRingCard({
    required this.title,
    required this.total,
    required this.taken,
    required this.upcoming,
    required this.missed,
    required this.skipped,
    this.nextDose,
  });

  final String title;
  final int total;
  final int taken;
  final int upcoming;
  final int missed;
  final int skipped;
  final Map<String, Object?>? nextDose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = total == 0 ? 0.0 : taken / total;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final doseEntry = nextDose;
    final nextDoseTime = doseEntry == null
        ? null
        : doseEntry['status'] == 'snoozed'
        ? DateTime.tryParse(doseEntry['snooze_until'] as String? ?? '') ??
              DateTime.parse(doseEntry['scheduled_at'] as String)
        : DateTime.parse(doseEntry['scheduled_at'] as String);
    final dose = doseEntry?['dose'] as num?;
    final amount = dose == null
        ? ''
        : dose == dose.toInt()
        ? dose.toInt().toString()
        : '$dose';
    final unit = doseEntry?['unit'] as String? ?? 'dose';
    final scheme = Theme.of(context).colorScheme;
    final textColor = scheme.onSurfaceVariant;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: isLight
          ? Theme.of(context).colorScheme.surfaceContainerLowest
          : Theme.of(context).colorScheme.surfaceContainer,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: isLight
              ? null
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [neonSurfaceRaised, neonSurface],
                ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontFamily: 'TiltNeon',
                        fontWeight: FontWeight.w700,
                        color: isLight ? forest : neonText,
                        letterSpacing: -.2,
                      ),
                    ),
                  ),
                  Text(
                    '$total ${S.t(context, 'scheduledDoses').toLowerCase()}',
                    style: TextStyle(fontSize: 11, color: textColor),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Row(
                children: [
                  Semantics(
                    label: S.t(context, 'scheduledDoses'),
                    value: '$taken / $total ${S.t(context, 'dosesTaken')}',
                    child: SizedBox(
                      width: 92,
                      height: 92,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: progress),
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 650),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) => CustomPaint(
                              size: const Size.square(92),
                              painter: _DoseRingPainter(
                                progress: value,
                                isLight: isLight,
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$taken/$total',
                                style: TextStyle(
                                  fontFamily: 'TiltNeon',
                                  color: isLight ? forest : neonText,
                                  fontSize: 23,
                                  height: 1,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                S.t(context, 'dosesTaken'),
                                style: TextStyle(color: textColor, fontSize: 9),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          upcoming == 0
                              ? missed > 0
                                    ? S.t(context, 'notLogged')
                                    : skipped > 0
                                    ? S.t(context, 'skipped')
                                    : S.t(context, 'upToDate')
                              : '${S.t(context, 'remaining')}: $upcoming',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 9),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: isLight
                                ? const Color(0xFFD8E6E3)
                                : const Color(0xFF2B4743),
                            valueColor: AlwaysStoppedAnimation(
                              isLight ? brand : neonMint,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: [
                            if (upcoming > 0)
                              _DoseStatusPill(
                                label: S.t(context, 'upcoming'),
                                count: upcoming,
                                color: isLight
                                    ? const Color(0xFF8A6D28)
                                    : neonAmber,
                              ),
                            if (missed > 0)
                              _DoseStatusPill(
                                label: S.t(context, 'notLogged'),
                                count: missed,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            if (skipped > 0)
                              _DoseStatusPill(
                                label: S.t(context, 'skipped'),
                                count: skipped,
                                color: isLight
                                    ? const Color(0xFF8A6D28)
                                    : const Color(0xFFFFB86B),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (doseEntry != null && nextDoseTime != null) ...[
                const SizedBox(height: 13),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
                  decoration: BoxDecoration(
                    color: isLight
                        ? scheme.surfaceContainerLow
                        : const Color(0xFF173C38),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: (isLight ? forest : neonMint).withValues(
                        alpha: .12,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 16,
                            color: isLight ? brand : neonMint,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            S.t(context, 'nextDose'),
                            style: TextStyle(
                              color: isLight ? brand : neonMint,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            localizedDateFormat(
                              context,
                              'h:mm a',
                            ).format(nextDoseTime),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        doseEntry['medicine_name'] as String? ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '$amount $unit  ·  ${doseEntry['member_name']}  ·  ${doseEntry['food']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: textColor),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              backgroundColor: isLight
                                  ? Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                  : neonMint.withValues(alpha: .13),
                              foregroundColor: isLight
                                  ? Theme.of(context)
                                        .colorScheme
                                        .onPrimaryContainer
                                  : neonMint,
                            ),
                            onPressed: () =>
                                _takeMedication(context, ref, doseEntry),
                            icon: const Icon(Icons.check_rounded, size: 17),
                            label: Text(S.t(context, 'markTaken')),
                          ),
                          const SizedBox(width: 4),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () => _snoozeMedication(ref, doseEntry),
                            icon: const Icon(Icons.snooze_rounded, size: 16),
                            label: Text(S.t(context, 'snooze')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DoseStatusPill extends StatelessWidget {
  const _DoseStatusPill({
    required this.label,
    required this.count,
    required this.color,
  });
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .11),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      '$count $label',
      style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
    ),
  );
}

class _DoseRingPainter extends CustomPainter {
  const _DoseRingPainter({required this.progress, required this.isLight});
  final double progress;
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 8;
    final track = Paint()
      ..color = isLight ? const Color(0xFFD3E3DF) : const Color(0xFF2B4743)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9;
    final arc = Paint()
      ..color = isLight ? brand : neonMint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);
    if (progress > 0) {
      final sweep = 6.28318530718 * progress.clamp(0.0, 1.0);
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawArc(rect, -1.57079632679, sweep, false, arc);
    }
  }

  @override
  bool shouldRepaint(_DoseRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isLight != isLight;
}

class _FamilyProgress extends ConsumerStatefulWidget {
  const _FamilyProgress({required this.members, required this.selectedDay});
  final List<Map<String, Object?>> members;
  final DateTime selectedDay;

  @override
  ConsumerState<_FamilyProgress> createState() => _FamilyProgressState();
}

class _FamilyProgressState extends ConsumerState<_FamilyProgress> {
  late Future<List<_MemberProgress>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant _FamilyProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDay != widget.selectedDay ||
        oldWidget.members != widget.members) {
      _future = _load();
    }
  }

  Future<List<_MemberProgress>> _load() async {
    final db = ref.read(databaseProvider);
    await db.ensureOccurrences(daysBack: 14, daysAhead: 21);
    return Future.wait(
      widget.members.map((member) async {
        final entries = await db.scheduleForDay(
          widget.selectedDay,
          memberId: member['id'] as int,
        );
        return _MemberProgress(
          member: member,
          total: entries.length,
          taken: entries.where((entry) => entry['status'] == 'taken').length,
          next: entries
              .where(
                (entry) =>
                    entry['status'] == 'upcoming' ||
                    entry['status'] == 'snoozed',
              )
              .length,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(selectedMemberProvider);
    return FutureBuilder<List<_MemberProgress>>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.length < 2) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(S.t(context, 'familyProgress')),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: snapshot.data!.length,
                separatorBuilder: (_, _) => const SizedBox(width: 9),
                itemBuilder: (context, index) {
                  final item = snapshot.data![index];
                  final memberId = item.member['id'] as int;
                  final active = selected == memberId;
                  final ratio = item.total == 0 ? 0.0 : item.taken / item.total;
                  final isLight =
                      Theme.of(context).brightness == Brightness.light;
                  return SizedBox(
                    width: 190,
                    child: Card(
                      color: active && isLight
                          ? Theme.of(context).colorScheme.primaryContainer
                          : active
                          ? Theme.of(context).colorScheme.primaryContainer
                          : (isLight
                                ? Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerLowest
                                : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainer),
                      elevation: active && !isLight ? 2 : 0,
                      shadowColor: neonMint.withValues(alpha: .03),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => ref
                            .read(selectedMemberProvider.notifier)
                            .select(memberId),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 45,
                                height: 45,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    CircularProgressIndicator(
                                      value: ratio,
                                      strokeWidth: 4,
                                      backgroundColor:
                                          (isLight ? brand : neonMint)
                                              .withValues(alpha: .16),
                                      valueColor: const AlwaysStoppedAnimation(
                                        neonMint,
                                      ),
                                    ),
                                    avatarFor(
                                      item.member,
                                      radius: 15,
                                      tint: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.member['name'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${item.taken}/${item.total} ${S.t(context, 'taken').toLowerCase()}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (item.next > 0)
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: lemon,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MemberProgress {
  const _MemberProgress({
    required this.member,
    required this.total,
    required this.taken,
    required this.next,
  });
  final Map<String, Object?> member;
  final int total;
  final int taken;
  final int next;
}

class _GettingStartedCard extends StatelessWidget {
  const _GettingStartedCard();

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .3),
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            S.t(context, 'setupTitle'),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            S.t(context, 'setupSubtitle'),
            style: TextStyle(
              height: 1.35,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 13),
          Wrap(
            spacing: 4,
            runSpacing: 0,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MedicineFormPage()),
                ),
                icon: const Icon(Icons.medication_outlined, size: 18),
                label: Text(S.t(context, 'addFirstMedicine')),
              ),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationSettingsPage(),
                  ),
                ),
                icon: const Icon(Icons.notifications_outlined, size: 18),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                label: Text(S.t(context, 'setupReminders')),
              ),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const WaterReminderPage()),
                ),
                icon: const Icon(Icons.water_drop_outlined, size: 18),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                label: Text(S.t(context, 'setupWaterGoal')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            S.t(context, 'setupSafety'),
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ReminderStatus extends ConsumerWidget {
  const _ReminderStatus();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(refreshProvider);
    return FutureBuilder<int>(
      future: ref
          .read(databaseProvider)
          .notificationSettings()
          .then((settings) => settings['enabled'] as int? ?? 0),
      builder: (context, snapshot) {
        if (snapshot.data != 0) return const SizedBox.shrink();
        final alertColor = Theme.of(context).colorScheme.error;
        return Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Card(
            color: Theme.of(context).colorScheme.errorContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: alertColor.withValues(alpha: .42)),
            ),
            child: ListTile(
              leading: Icon(
                Icons.notifications_paused_outlined,
                color: alertColor,
              ),
              title: Text(
                S.t(context, 'remindersOffNotice'),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
              trailing: Icon(Icons.chevron_right, size: 20, color: alertColor),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NotificationSettingsPage(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WaterCard extends ConsumerStatefulWidget {
  const _WaterCard({required this.memberId, required this.fallbackMembers});
  final int? memberId;
  final List<Map<String, Object?>> fallbackMembers;

  @override
  ConsumerState<_WaterCard> createState() => _WaterCardState();
}

class _WaterCardState extends ConsumerState<_WaterCard>
    with SingleTickerProviderStateMixin {
  late Future<(int, int)> _waterValues;
  late final AnimationController _waterMotion;

  @override
  void initState() {
    super.initState();
    _waterValues = _values();
    _waterMotion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _waterMotion.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _WaterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.memberId != oldWidget.memberId ||
        !identical(widget.fallbackMembers, oldWidget.fallbackMembers)) {
      _waterValues = _values();
    }
  }

  Future<(int, int)> _values() async {
    final db = ref.read(databaseProvider);
    final id =
        widget.memberId ??
        (widget.fallbackMembers.isEmpty
            ? await db.ensureStarterProfile()
            : widget.fallbackMembers.first['id'] as int);
    final goal = await db.waterGoal(id);
    final now = DateTime.now();
    final logs = await db.waterLogs(
      DateTime(now.year, now.month, now.day),
      DateTime(now.year, now.month, now.day).add(const Duration(days: 1)),
      memberId: id,
    );
    final total = logs.fold<int>(0, (sum, e) => sum + (e['amount_ml'] as int));
    return (total, goal['target_ml'] as int);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<(int, int)>(
    future: _waterValues,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(22),
            child: LinearProgressIndicator(),
          ),
        );
      }
      final amount = snapshot.data!.$1;
      final target = snapshot.data!.$2;
      final ratio = target == 0 ? 0.0 : (amount / target).clamp(0.0, 1.0);
      // Keep the glass responsive even when the user hasn't set a goal yet.
      // This capacity is only a visual scale; the goal progress remains unset.
      final glassRatio = (amount / (target > 0 ? target : 2500)).clamp(
        0.0,
        1.0,
      );
      final remaining = (target - amount).clamp(0, target);
      final isLight = Theme.of(context).brightness == Brightness.light;
      final scheme = Theme.of(context).colorScheme;
      return Card(
        color: isLight
            ? Theme.of(context).colorScheme.surfaceContainerLowest
            : Theme.of(context).colorScheme.surfaceContainer,
        elevation: isLight ? 0 : 1,
        shadowColor: isLight
            ? Colors.transparent
            : neonAqua.withValues(alpha: .035),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      S.t(context, 'waterProgress'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: isLight ? forest : neonText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Semantics(
                    label: S.t(context, 'waterProgress'),
                    value: '$amount ml${target > 0 ? ' of $target ml' : ''}',
                    child: SizedBox(
                      width: 62,
                      height: 78,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: glassRatio),
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.easeOutCubic,
                        builder: (context, fill, _) => CustomPaint(
                          painter: _WaterGlassPainter(
                            progress: fill,
                            isLight: isLight,
                            waveMotion: _waterMotion,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$amount',
                                style: const TextStyle(
                                  fontFamily: 'TiltNeon',
                                  fontSize: 29,
                                  height: 1.05,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const TextSpan(
                                text: ' ml',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: isLight ? forest : neonText),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          target > 0
                              ? '${S.t(context, 'goal')}: $target ml'
                              : S.t(context, 'waterLoggedToday'),
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 7,
                            backgroundColor: isLight
                                ? const Color(0xFFD8E6E3)
                                : const Color(0xFF2B4743),
                            valueColor: AlwaysStoppedAnimation(
                              isLight ? mint : neonMint,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          target > 0
                              ? '$remaining ml ${S.t(context, 'remainingWater')}'
                              : S.t(context, 'waterGoalNotSet'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ...[150, 250, 500].map(
                    (ml) => Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: ml == 500 ? 0 : 8),
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: isLight
                                ? Theme.of(context).colorScheme.primaryContainer
                                : neonMint.withValues(alpha: .13),
                            foregroundColor: isLight
                                ? Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer
                                : neonMint,
                          ),
                          onPressed: () => _add(ml),
                          child: Text('$ml ml'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    onPressed: () => _custom(context),
                    tooltip: S.t(context, 'addWater'),
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      backgroundColor: isLight
                          ? Theme.of(context).colorScheme.primaryContainer
                          : neonMint.withValues(alpha: .13),
                      foregroundColor: isLight
                          ? Theme.of(context).colorScheme.onPrimaryContainer
                          : neonMint,
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  Future<void> _add(int amount) async {
    final id =
        widget.memberId ??
        (widget.fallbackMembers.isEmpty
            ? await ref.read(databaseProvider).ensureStarterProfile()
            : widget.fallbackMembers.first['id'] as int);
    await ref.read(databaseProvider).addWater(id, amount);
    if (mounted) {
      setState(() => _waterValues = _values());
      ref.read(waterIntakeRefreshProvider.notifier).refresh();
    }
  }

  Future<void> _custom(BuildContext context) async {
    final controller = TextEditingController();
    final amount = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.t(context, 'addWater')),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: S.t(context, 'amountInMl')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(S.t(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text)),
            child: Text(S.t(context, 'addWater')),
          ),
        ],
      ),
    );
    if (amount != null && amount > 0) await _add(amount);
    if (amount != null && amount <= 0 && context.mounted) {
      showMessage(context, S.t(context, 'enterPositiveAmount'));
    }
  }
}

class _WaterGlassPainter extends CustomPainter {
  _WaterGlassPainter({
    required this.progress,
    required this.isLight,
    required this.waveMotion,
  }) : super(repaint: waveMotion);
  final double progress;
  final bool isLight;
  final Animation<double> waveMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final body = Path()
      ..moveTo(width * .18, height * .08)
      ..lineTo(width * .82, height * .08)
      ..lineTo(width * .71, height * .88)
      ..quadraticBezierTo(width * .69, height * .95, width * .61, height * .95)
      ..lineTo(width * .39, height * .95)
      ..quadraticBezierTo(width * .31, height * .95, width * .29, height * .88)
      ..close();
    final inner = Path()
      ..moveTo(width * .24, height * .14)
      ..lineTo(width * .76, height * .14)
      ..lineTo(width * .67, height * .85)
      ..quadraticBezierTo(width * .66, height * .89, width * .6, height * .89)
      ..lineTo(width * .4, height * .89)
      ..quadraticBezierTo(width * .34, height * .89, width * .33, height * .85)
      ..close();

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(width * .5, height * .98),
        width: width * .72,
        height: height * .07,
      ),
      Paint()
        ..color = (isLight ? const Color(0xFF8CB9B2) : neonMint).withValues(
          alpha: isLight ? .22 : .12,
        ),
    );
    canvas.drawPath(
      body,
      Paint()
        ..color = isLight ? const Color(0x88FFFFFF) : const Color(0x22FFFFFF)
        ..style = PaintingStyle.fill,
    );

    if (progress > 0) {
      canvas.save();
      canvas.clipPath(inner);
      final top = height * .15;
      final bottom = height * .9;
      final waterY = bottom - (bottom - top) * progress.clamp(0.0, 1.0);
      final phase = waveMotion.value * math.pi * 2;
      final waveHeight = height * .04;
      final water = Path()
        ..moveTo(width * .2, waterY + math.sin(phase) * waveHeight)
        ..cubicTo(
          width * .36,
          waterY + math.sin(phase + math.pi / 2) * waveHeight,
          width * .63,
          waterY + math.sin(phase + math.pi * 1.5) * waveHeight,
          width * .8,
          waterY + math.sin(phase + math.pi * 2) * waveHeight,
        )
        ..lineTo(width * .8, height)
        ..lineTo(width * .2, height)
        ..close();
      if (!isLight) {
        canvas.drawPath(
          water,
          Paint()
            ..color = neonAqua.withValues(alpha: .16)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      canvas.drawPath(
        water,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isLight
                ? const [Color(0xFF58C9B9), Color(0xFF0D9488)]
                : const [neonAqua, neonMint],
          ).createShader(Rect.fromLTWH(0, waterY, width, height - waterY)),
      );
      final bubblePaint = Paint()..color = const Color(0xAAFFFFFF);
      for (final bubble in [
        (width * .43, (phase / (math.pi * 2)) % 1),
        (width * .62, ((phase / (math.pi * 2) + .5) % 1)),
      ]) {
        final bubbleY = bottom - height * (.04 + bubble.$2 * .24);
        if (bubbleY > waterY && bubbleY < bottom - 4) {
          canvas.drawCircle(
            Offset(bubble.$1, bubbleY),
            width * .04,
            bubblePaint,
          );
        }
      }
      canvas.restore();
    }

    if (!isLight) {
      canvas.drawPath(
        body,
        Paint()
          ..color = neonMint.withValues(alpha: .14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas.drawPath(
      body,
      Paint()
        ..color = isLight ? brand : neonMint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawLine(
      Offset(width * .16, height * .08),
      Offset(width * .84, height * .08),
      Paint()
        ..color = isLight ? brand : neonMint
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WaterGlassPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.isLight != isLight ||
      oldDelegate.waveMotion != waveMotion;
}

Map<String, Object?>? _nextPendingDose(List<Map<String, Object?>> entries) {
  final pending = entries
      .where(
        (entry) =>
            entry['status'] == 'upcoming' || entry['status'] == 'snoozed',
      )
      .toList();
  DateTime timeOf(Map<String, Object?> entry) {
    if (entry['status'] == 'snoozed') {
      final snoozeUntil = DateTime.tryParse(
        entry['snooze_until'] as String? ?? '',
      );
      if (snoozeUntil != null) return snoozeUntil;
    }
    return DateTime.parse(entry['scheduled_at'] as String);
  }

  pending.sort((a, b) => timeOf(a).compareTo(timeOf(b)));
  return pending.isEmpty ? null : pending.first;
}

class _MedicineStockAlerts extends StatelessWidget {
  const _MedicineStockAlerts({required this.medicines});
  final AsyncValue<List<Map<String, Object?>>> medicines;

  @override
  Widget build(BuildContext context) => medicines.when(
    loading: () => const SizedBox.shrink(),
    error: (_, _) => const SizedBox.shrink(),
    data: (items) {
      final today = DateUtils.dateOnly(DateTime.now());
      final alerts = <_MedicineAlertItem>[];
      for (final medicine in items) {
        if ((medicine['tracking_enabled'] as int? ?? 1) != 1) continue;
        final reasons = <String>[];
        final stock = (medicine['current_quantity'] as num?)?.toDouble();
        final threshold = (medicine['refill_threshold'] as num?)?.toDouble();
        if (stock != null && threshold != null && stock <= threshold) {
          final count = stock == stock.roundToDouble()
              ? stock.toInt().toString()
              : stock.toStringAsFixed(1);
          reasons.add(
            S
                .t(context, 'lowStockAlert')
                .replaceFirst('{count}', count)
                .replaceFirst(
                  '{unit}',
                  medicine['stock_unit'] as String? ?? 'dose',
                ),
          );
        }
        final expiry = DateTime.tryParse(
          medicine['expiry_date'] as String? ?? '',
        );
        var isExpired = false;
        if (expiry != null) {
          final expiryDay = DateUtils.dateOnly(expiry);
          final days = (medicine['warning_days'] as num?)?.toInt() ?? 7;
          if (!expiryDay.isAfter(today.add(Duration(days: days)))) {
            final remainingDays = expiryDay.difference(today).inDays;
            isExpired = expiryDay.isBefore(today);
            final expiryMessage = isExpired
                ? S.t(context, 'medicineExpired')
                : remainingDays == 0
                ? S.t(context, 'expiresToday')
                : S
                      .t(context, 'expiresInDays')
                      .replaceFirst('{days}', '$remainingDays');
            reasons.add(expiryMessage);
          }
        }
        if (reasons.isNotEmpty) {
          alerts.add(
            _MedicineAlertItem(
              name: medicine['name'] as String? ?? '',
              memberName: medicine['member_name'] as String? ?? '',
              reasons: reasons,
              isExpired: isExpired,
            ),
          );
        }
      }
      if (alerts.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(S.t(context, 'medicineAlerts')),
            ...alerts.take(3).map((alert) {
              final color = alert.isExpired
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.tertiary;
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MedicinesPage()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          alert.isExpired
                              ? Icons.event_busy_rounded
                              : Icons.inventory_2_outlined,
                          color: color,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                alert.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                alert.reasons.join(' · '),
                                style: TextStyle(
                                  color: color,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                alert.memberName,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      );
    },
  );
}

class _MedicineAlertItem {
  const _MedicineAlertItem({
    required this.name,
    required this.memberName,
    required this.reasons,
    required this.isExpired,
  });

  final String name;
  final String memberName;
  final List<String> reasons;
  final bool isExpired;
}

class MedicationOccurrenceCard extends ConsumerWidget {
  const MedicationOccurrenceCard({super.key, required this.entry});
  final Map<String, Object?> entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final time = localizedDateFormat(
      context,
      'h:mm a',
    ).format(DateTime.parse(entry['scheduled_at'] as String));
    final status = entry['status'] as String;
    final scheduledAt = DateTime.parse(entry['scheduled_at'] as String);
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(scheduledAt, now);
    final isFutureDay = DateTime(
      scheduledAt.year,
      scheduledAt.month,
      scheduledAt.day,
    ).isAfter(DateTime(now.year, now.month, now.day));
    final dose = entry['dose'] as num;
    final unit = entry['unit'] as String? ?? 'dose';
    final strength = (entry['strength'] as String? ?? '').trim();
    final prescriptionInstructions = (entry['instructions'] as String? ?? '')
        .trim();
    final actualAt = DateTime.tryParse(entry['actual_at'] as String? ?? '');
    final wasTakenLate =
        status == 'taken' && actualAt != null && actualAt.isAfter(scheduledAt);
    final displayStatus = status == 'missed' && isToday ? 'notLogged' : status;
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: isLight
                        ? Theme.of(context).colorScheme.primaryContainer
                        : neonMint.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.medication_outlined,
                    color: isLight ? brand : neonMint,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry['medicine_name'] as String,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${dose == dose.toInt() ? dose.toInt() : dose} $unit${strength.isEmpty ? '' : ' · $strength'}  ·  $time',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        '${entry['member_name']}  ·  ${entry['food']}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(
                  displayStatus,
                  label: wasTakenLate ? S.t(context, 'takenLate') : null,
                ),
              ],
            ),
            if ((status == 'upcoming' || status == 'snoozed') &&
                !isFutureDay) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _take(context, ref),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(S.t(context, 'markTaken')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: S.t(context, 'skip'),
                    onPressed: () => _skip(context, ref),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  IconButton.filledTonal(
                    tooltip: S.t(context, 'snooze'),
                    onPressed: () => _snooze(context, ref),
                    icon: const Icon(Icons.snooze_rounded),
                  ),
                ],
              ),
            ],
            if (status == 'missed' && isToday) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.t(context, 'lateDoseGuidance'),
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (prescriptionInstructions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        S.t(context, 'savedPrescriptionInstructions'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(prescriptionInstructions),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _take(context, ref),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(S.t(context, 'recordAsTaken')),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _snooze(context, ref),
                  icon: const Icon(Icons.snooze_rounded),
                  label: Text(S.t(context, 'remindMeLater')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _take(BuildContext context, WidgetRef ref) async {
    await _takeMedication(context, ref, entry);
  }

  Future<void> _skip(BuildContext context, WidgetRef ref) async {
    await _skipMedication(ref, entry);
  }

  Future<void> _snooze(BuildContext context, WidgetRef ref) async {
    await _snoozeMedication(ref, entry);
  }
}

Future<void> _takeMedication(
  BuildContext context,
  WidgetRef ref,
  Map<String, Object?> entry,
) async {
  final logId = entry['id'] as int;
  final wasMissed = entry['status'] == 'missed';
  final changed = await ref
      .read(databaseProvider)
      .updateMedicationStatus(logId, 'taken');
  if (!changed && context.mounted) {
    showMessage(context, S.t(context, 'alreadyRecorded'));
  } else if (changed && wasMissed && context.mounted) {
    showMessage(context, S.t(context, 'lateDoseRecorded'));
  }
  await ref.read(notificationServiceProvider).cancelForLog(logId);
  await ref.read(notificationServiceProvider).rebuildSchedules();
  ref.read(refreshProvider.notifier).refresh();
}

Future<void> _skipMedication(WidgetRef ref, Map<String, Object?> entry) async {
  final logId = entry['id'] as int;
  await ref.read(databaseProvider).updateMedicationStatus(logId, 'skipped');
  await ref.read(notificationServiceProvider).cancelForLog(logId);
  await ref.read(notificationServiceProvider).rebuildSchedules();
  ref.read(refreshProvider.notifier).refresh();
}

Future<void> _snoozeMedication(
  WidgetRef ref,
  Map<String, Object?> entry,
) async {
  final db = ref.read(databaseProvider);
  final settings = await db.notificationSettings();
  final minutes = settings['snooze_minutes'] as int;
  final logId = entry['id'] as int;
  final detail = await db.logDetails(logId);
  await db.updateMedicationStatus(logId, 'snoozed', snoozeMinutes: minutes);
  if (detail != null) {
    await ref.read(notificationServiceProvider).scheduleSnooze(detail, minutes);
  }
  ref.read(refreshProvider.notifier).refresh();
}
