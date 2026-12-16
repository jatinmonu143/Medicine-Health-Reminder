import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/app_database.dart';
import '../../services/bmi_calculator.dart';
import '../../services/step_counter_service.dart';
import '../../state/providers.dart';
import '../shared.dart';
import 'bmi.dart';
import 'medicines.dart';
import 'profile_tools.dart';
import 'schedule_history.dart';

enum HealthFeatureCategory { monitoring, medicine, family, wellness, reports }

class HealthFeature {
  const HealthFeature({
    required this.key,
    required this.nameKey,
    required this.descriptionKey,
    required this.category,
    required this.icon,
    this.core = false,
    this.categories = const [],
  });

  final String key;
  final String nameKey;
  final String descriptionKey;
  final HealthFeatureCategory category;
  final IconData icon;
  final bool core;
  final List<String> categories;
}

class _DashboardFeatureHeader extends StatelessWidget {
  const _DashboardFeatureHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.leadingVisual,
    this.trailing,
    this.dragIndex,
    this.showDragHandle = false,
    this.onTitleTap,
    this.semanticSummary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? leadingVisual;
  final Widget? trailing;
  final int? dragIndex;
  final bool showDragHandle;
  final VoidCallback? onTitleTap;
  final String? semanticSummary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final titleAndSubtitle = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.2,
            ),
          ),
        ],
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showDragHandle && dragIndex != null) ...[
          ReorderableDelayedDragStartListener(
            index: dragIndex!,
            child: SizedBox(
              width: 30,
              height: 48,
              child: Icon(
                Icons.drag_indicator_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: leadingVisual ?? Icon(icon, color: scheme.primary, size: 29),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: onTitleTap == null
              ? titleAndSubtitle
              : Semantics(
                  button: true,
                  label: semanticSummary == null
                      ? '$title. $subtitle'
                      : '$title. $semanticSummary',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onTitleTap,
                    child: titleAndSubtitle,
                  ),
                ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

String healthFeatureNameKey(String key) => switch (key) {
  'health_vitals' => 'healthVitalsTracker',
  'weight_bmi' => 'weightBmiTracker',
  'health_journal' => 'healthJournal',
  'prescription_locker' => 'prescriptionLocker',
  'medicine_cabinet' => 'medicineCabinet',
  'document_vault' => 'documentVault',
  'appointments' => 'appointmentManager',
  'family_calendar' => 'familyHealthCalendar',
  'emergency_card' => 'emergencyHealthCard',
  'step_counter' => 'stepCounter',
  'sleep_tracker' => 'sleepTracker',
  'meal_diary' => 'mealDiary',
  'vaccinations' => 'vaccinationTracker',
  'health_reports' => 'healthReports',
  'medical_expenses' => 'medicalExpenses',
  _ => 'allHealthFeatures',
};

const healthFeatures = <HealthFeature>[
  HealthFeature(
    key: 'health_vitals',
    nameKey: 'healthVitalsTracker',
    descriptionKey: 'healthVitalsDesc',
    category: HealthFeatureCategory.monitoring,
    icon: Icons.monitor_heart_rounded,
    categories: [
      'bloodPressure',
      'bloodSugar',
      'heartRate',
      'bodyTemperature',
      'oxygenLevel',
      'weight',
    ],
  ),
  HealthFeature(
    key: 'weight_bmi',
    nameKey: 'weightBmiTracker',
    descriptionKey: 'weightBmiDesc',
    category: HealthFeatureCategory.monitoring,
    icon: Icons.monitor_weight_rounded,
    core: true,
  ),
  HealthFeature(
    key: 'health_journal',
    nameKey: 'healthJournal',
    descriptionKey: 'healthJournalDesc',
    category: HealthFeatureCategory.monitoring,
    icon: Icons.edit_note_rounded,
    categories: ['symptoms', 'pain', 'sleepNote', 'mood', 'energy'],
  ),
  HealthFeature(
    key: 'prescription_locker',
    nameKey: 'prescriptionLocker',
    descriptionKey: 'prescriptionLockerDesc',
    category: HealthFeatureCategory.medicine,
    icon: Icons.folder_special_rounded,
    categories: [
      'prescriptions',
      'labReports',
      'medicalRecords',
      'scansDocuments',
    ],
  ),
  HealthFeature(
    key: 'medicine_cabinet',
    nameKey: 'medicineCabinet',
    descriptionKey: 'medicineCabinetDesc',
    category: HealthFeatureCategory.medicine,
    icon: Icons.medication_liquid_rounded,
    core: true,
  ),
  HealthFeature(
    key: 'document_vault',
    nameKey: 'documentVault',
    descriptionKey: 'documentVaultDesc',
    category: HealthFeatureCategory.medicine,
    icon: Icons.snippet_folder_rounded,
    categories: ['labReport', 'imaging', 'otherDocument'],
  ),
  HealthFeature(
    key: 'appointments',
    nameKey: 'appointmentManager',
    descriptionKey: 'appointmentManagerDesc',
    category: HealthFeatureCategory.family,
    icon: Icons.event_available_rounded,
    categories: ['doctor', 'clinic'],
  ),
  HealthFeature(
    key: 'family_calendar',
    nameKey: 'familyHealthCalendar',
    descriptionKey: 'familyHealthCalendarDesc',
    category: HealthFeatureCategory.family,
    icon: Icons.calendar_month_rounded,
    categories: [
      'appointment',
      'checkup',
      'refill',
      'vaccination',
      'familyEvent',
    ],
  ),
  HealthFeature(
    key: 'emergency_card',
    nameKey: 'emergencyHealthCard',
    descriptionKey: 'emergencyHealthCardDesc',
    category: HealthFeatureCategory.family,
    icon: Icons.emergency_rounded,
  ),
  HealthFeature(
    key: 'step_counter',
    nameKey: 'stepCounter',
    descriptionKey: 'stepCounterDesc',
    category: HealthFeatureCategory.wellness,
    icon: Icons.directions_walk_rounded,
  ),
  HealthFeature(
    key: 'sleep_tracker',
    nameKey: 'sleepTracker',
    descriptionKey: 'sleepTrackerDesc',
    category: HealthFeatureCategory.wellness,
    icon: Icons.bedtime_rounded,
  ),
  HealthFeature(
    key: 'meal_diary',
    nameKey: 'mealDiary',
    descriptionKey: 'mealDiaryDesc',
    category: HealthFeatureCategory.wellness,
    icon: Icons.restaurant_rounded,
    categories: ['breakfast', 'lunch', 'dinner', 'snack'],
  ),
  HealthFeature(
    key: 'vaccinations',
    nameKey: 'vaccinationTracker',
    descriptionKey: 'vaccinationTrackerDesc',
    category: HealthFeatureCategory.family,
    icon: Icons.vaccines_rounded,
    categories: ['vaccination'],
  ),
  HealthFeature(
    key: 'health_reports',
    nameKey: 'healthReports',
    descriptionKey: 'healthReportsDesc',
    category: HealthFeatureCategory.reports,
    icon: Icons.analytics_rounded,
    core: true,
  ),
  HealthFeature(
    key: 'medical_expenses',
    nameKey: 'medicalExpenses',
    descriptionKey: 'medicalExpensesDesc',
    category: HealthFeatureCategory.reports,
    icon: Icons.account_balance_wallet_rounded,
    categories: [
      'expenseMedicine',
      'expenseConsultation',
      'expenseLab',
      'expenseHospital',
    ],
  ),
];

HealthFeature healthFeature(String key) => healthFeatures.firstWhere(
  (feature) => feature.key == key,
  orElse: () => healthFeatures.first,
);

String _categoryTitleKey(HealthFeatureCategory category) => switch (category) {
  HealthFeatureCategory.monitoring => 'healthMonitoring',
  HealthFeatureCategory.medicine => 'medicineRecords',
  HealthFeatureCategory.family => 'familyAppointments',
  HealthFeatureCategory.wellness => 'dailyWellness',
  HealthFeatureCategory.reports => 'reportsManagement',
};

Color _categoryColor(BuildContext context, HealthFeatureCategory category) {
  final scheme = Theme.of(context).colorScheme;
  return switch (category) {
    HealthFeatureCategory.monitoring => scheme.primary,
    HealthFeatureCategory.medicine => scheme.secondary,
    HealthFeatureCategory.family => scheme.tertiary,
    HealthFeatureCategory.wellness => scheme.primary,
    HealthFeatureCategory.reports => scheme.secondary,
  };
}

class _HealthDiscovery {
  const _HealthDiscovery({
    required this.settings,
    required this.counts,
    required this.suggestions,
  });
  final Map<String, bool> settings;
  final Map<String, int> counts;
  final List<({HealthFeature feature, String reasonKey})> suggestions;
  bool enabled(HealthFeature feature) =>
      feature.core || settings[feature.key] == true;
}

Future<_HealthDiscovery> _loadHealthDiscovery(AppDatabase db) async {
  final settings = await db.healthFeatureSettings();
  final counts = await db.healthRecordCounts();
  final profiles = await db.familyMembers();
  final medicines = await db.medicines(includeArchived: true);
  final ideas = <(String, String)>[];
  if ((counts['health_vitals'] ?? 0) == 0) {
    ideas.add(('health_vitals', 'featureWhyVitals'));
  }
  if ((counts['weight_bmi'] ?? 0) == 0) {
    ideas.add(('weight_bmi', 'featureWhyWeight'));
  }
  if (profiles.length > 1) ideas.add(('family_calendar', 'featureWhyFamily'));
  if ((counts['prescription_locker'] ?? 0) == 0) {
    ideas.add(('prescription_locker', 'featureWhyPrescriptions'));
  }
  if ((counts['emergency_card'] ?? 0) == 0) {
    ideas.add(('emergency_card', 'featureWhyEmergency'));
  }
  if ((counts['health_journal'] ?? 0) == 0) {
    ideas.add(('health_journal', 'featureWhyJournal'));
  }
  if (medicines.any((m) {
    final quantity = (m['current_quantity'] as num?)?.toDouble();
    final threshold = (m['refill_threshold'] as num?)?.toDouble();
    return quantity != null && threshold != null && quantity <= threshold;
  })) {
    ideas.add(('medicine_cabinet', 'featureWhyRefill'));
  }
  final upcomingAppointments = await db.healthRecords(
    featureKey: 'appointments',
  );
  if (upcomingAppointments.any((record) {
    final date = DateTime.tryParse(record['recorded_at'] as String? ?? '');
    return date != null &&
        date.isAfter(DateTime.now()) &&
        date.isBefore(DateTime.now().add(const Duration(days: 30)));
  })) {
    ideas.add(('appointments', 'featureWhyAppointments'));
  }
  final waterEntries = await db.waterLogs(DateTime(1900), DateTime(2200));
  if (waterEntries.isNotEmpty) {
    ideas.add(('health_reports', 'featureWhyReports'));
  }
  final dismissed = await db.dismissedHealthSuggestions();
  final suggestions = <({HealthFeature feature, String reasonKey})>[];
  for (final (key, reason) in ideas) {
    if (dismissed.contains(key)) continue;
    if (suggestions.any((entry) => entry.feature.key == key)) continue;
    suggestions.add((feature: healthFeature(key), reasonKey: reason));
  }
  return _HealthDiscovery(
    settings: settings,
    counts: counts,
    suggestions: suggestions.take(3).toList(),
  );
}

class ExploreHealthFeatures extends ConsumerWidget {
  const ExploreHealthFeatures({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(refreshProvider);
    ref.watch(waterIntakeRefreshProvider);
    final db = ref.read(databaseProvider);
    final future = ref
        .read(databaseProvider)
        .healthFeatureSettings()
        .then((_) => _loadHealthDiscovery(db));
    return FutureBuilder<_HealthDiscovery>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const SizedBox.shrink();
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final data = snapshot.data!;
        final enabledCount = healthFeatures.where(data.enabled).length;
        final availableCount = healthFeatures
            .where(
              (feature) =>
                  feature.key != 'weight_bmi' && !data.enabled(feature),
            )
            .length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            Icons.health_and_safety_rounded,
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                S.t(context, 'smartHealthTitle'),
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                S.t(context, 'smartHealthSubtitle'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _FeatureCountPill(
                          icon: Icons.check_circle_outline,
                          label: S.t(context, 'enabledFeatures'),
                          value: enabledCount,
                        ),
                        const SizedBox(width: 8),
                        _FeatureCountPill(
                          icon: Icons.add_circle_outline,
                          label: S.t(context, 'availableFeatures'),
                          value: availableCount,
                        ),
                      ],
                    ),
                    if (data.suggestions.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              S.t(context, 'recommended'),
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          IconButton(
                            tooltip: S.t(context, 'refreshSuggestions'),
                            onPressed: () =>
                                ref.read(refreshProvider.notifier).refresh(),
                            icon: const Icon(Icons.refresh_rounded, size: 19),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      ...data.suggestions
                          .take(2)
                          .map(
                            (suggestion) => Padding(
                              padding: const EdgeInsets.only(top: 7),
                              child: _SuggestedFeatureTile(
                                feature: suggestion.feature,
                                reasonKey: suggestion.reasonKey,
                                enabled: data.enabled(suggestion.feature),
                                onTap: () => _openFeatureDetail(
                                  context,
                                  suggestion.feature,
                                ),
                                onDismiss: () async {
                                  await ref
                                      .read(databaseProvider)
                                      .dismissHealthSuggestion(
                                        suggestion.feature.key,
                                      );
                                  ref.read(refreshProvider.notifier).refresh();
                                },
                              ),
                            ),
                          ),
                    ] else ...[
                      const SizedBox(height: 14),
                      Text(
                        S.t(context, 'noHealthSuggestions'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _openFeatureList(context),
                        icon: const Icon(Icons.grid_view_rounded),
                        label: Text(S.t(context, 'exploreAllFeatures')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MedicineCabinetDashboardData {
  const _MedicineCabinetDashboardData({
    required this.medicineCount,
    required this.trackedMedicineCount,
    required this.lowStockMedicineCount,
    required this.expiredMedicineCount,
    required this.firstExpiredMedicine,
    required this.firstExpiredDate,
    required this.nextExpiryMedicine,
    required this.nextExpiryDate,
  });

  final int medicineCount;
  final int trackedMedicineCount;
  final int lowStockMedicineCount;
  final int expiredMedicineCount;
  final String? firstExpiredMedicine;
  final DateTime? firstExpiredDate;
  final String? nextExpiryMedicine;
  final DateTime? nextExpiryDate;
}

Future<_MedicineCabinetDashboardData> _loadMedicineCabinetDashboardData(
  AppDatabase db,
  int? requestedMemberId,
) async {
  final memberId = requestedMemberId ?? await db.ensureStarterProfile();
  final medicines = await db.medicines(memberId: memberId);
  final today = DateUtils.dateOnly(DateTime.now());
  var trackedMedicineCount = 0;
  var lowStockMedicineCount = 0;
  var expiredMedicineCount = 0;
  String? firstExpiredMedicine;
  DateTime? firstExpiredDate;
  String? nextExpiryMedicine;
  DateTime? nextExpiryDate;
  for (final medicine in medicines) {
    if ((medicine['tracking_enabled'] as int? ?? 1) != 1) continue;
    trackedMedicineCount++;
    final quantity = (medicine['current_quantity'] as num?)?.toDouble();
    final threshold = (medicine['refill_threshold'] as num?)?.toDouble();
    if (quantity != null && threshold != null && quantity <= threshold) {
      lowStockMedicineCount++;
    }
    final parsedExpiry = DateTime.tryParse(
      medicine['expiry_date'] as String? ?? '',
    );
    if (parsedExpiry == null) continue;
    final expiry = DateUtils.dateOnly(parsedExpiry.toLocal());
    if (expiry.isBefore(today)) {
      expiredMedicineCount++;
      if (firstExpiredDate == null || expiry.isAfter(firstExpiredDate)) {
        firstExpiredDate = expiry;
        firstExpiredMedicine = medicine['name'] as String?;
      }
      continue;
    }
    if (nextExpiryDate == null || expiry.isBefore(nextExpiryDate)) {
      nextExpiryDate = expiry;
      nextExpiryMedicine = medicine['name'] as String?;
    }
  }
  return _MedicineCabinetDashboardData(
    medicineCount: medicines.length,
    trackedMedicineCount: trackedMedicineCount,
    lowStockMedicineCount: lowStockMedicineCount,
    expiredMedicineCount: expiredMedicineCount,
    firstExpiredMedicine: firstExpiredMedicine,
    firstExpiredDate: firstExpiredDate,
    nextExpiryMedicine: nextExpiryMedicine,
    nextExpiryDate: nextExpiryDate,
  );
}

class _HealthReportsDashboardData {
  const _HealthReportsDashboardData({
    required this.waterMlToday,
    required this.weekStart,
    required this.weekEnd,
    required this.takenDoses,
    required this.expectedDoses,
    required this.vitals,
    required this.labReports,
    required this.recordSummaries,
    required this.bmi,
    required this.weightKg,
  });

  final int waterMlToday;
  final DateTime weekStart;
  final DateTime weekEnd;
  final int takenDoses;
  final int expectedDoses;
  final List<Map<String, Object?>> vitals;
  final List<Map<String, Object?>> labReports;
  final Map<String, Map<String, Object?>> recordSummaries;
  final double? bmi;
  final double? weightKg;
}

Future<_HealthReportsDashboardData> _loadHealthReportsDashboardData(
  AppDatabase db,
  int? requestedMemberId,
) async {
  final memberId = requestedMemberId ?? await db.ensureStarterProfile();
  final now = DateTime.now();
  final today = DateUtils.dateOnly(now);
  final tomorrow = today.add(const Duration(days: 1));
  final weekStart = today.subtract(Duration(days: today.weekday - 1));
  final report = await db.reportSummary(today, tomorrow, memberId: memberId);
  final rawMedication = report['medication'];
  final medication = rawMedication is Map
      ? <String, int>{
          for (final entry in rawMedication.entries)
            if (entry.key is String)
              entry.key as String: (entry.value as num?)?.toInt() ?? 0,
        }
      : const <String, int>{};
  final taken = medication['taken'] ?? 0;
  final expected =
      taken +
      (medication['missed'] ?? 0) +
      (medication['skipped'] ?? 0) +
      (medication['snoozed'] ?? 0);
  final vitals = await db.healthRecords(
    featureKey: 'health_vitals',
    memberId: memberId,
  );
  final documents = await db.healthRecords(
    featureKey: 'document_vault',
    memberId: memberId,
  );
  final labReports = documents
      .where((record) => record['category'] == 'labReport')
      .toList();
  final recordSummaries = await db.healthFeatureDashboardSummary(memberId);
  final bmiRecord = await db.bmiMeasurement(memberId);
  final bmi = (bmiRecord?['bmi'] as num?)?.toDouble();
  final weight = (bmiRecord?['weight_kg'] as num?)?.toDouble();

  return _HealthReportsDashboardData(
    waterMlToday: (report['water_ml'] as num?)?.toInt() ?? 0,
    weekStart: weekStart,
    weekEnd: weekStart.add(const Duration(days: 6)),
    takenDoses: taken,
    expectedDoses: expected,
    vitals: vitals,
    labReports: labReports,
    recordSummaries: recordSummaries,
    bmi: bmi != null && bmi.isFinite ? bmi : null,
    weightKg: weight != null && weight.isFinite && weight > 0 ? weight : null,
  );
}

class HealthReportsQuickAccess extends ConsumerWidget {
  const HealthReportsQuickAccess({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refresh = ref.watch(refreshProvider);
    final waterRefresh = ref.watch(waterIntakeRefreshProvider);
    final memberId = ref.watch(selectedMemberProvider);
    final db = ref.read(databaseProvider);

    return FutureBuilder<_HealthReportsDashboardData>(
      key: ValueKey(
        'health-reports-dashboard-$memberId-$refresh-$waterRefresh',
      ),
      future: _loadHealthReportsDashboardData(db, memberId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.analytics_outlined),
              title: Text(S.t(context, 'healthReports')),
              subtitle: Text(S.t(context, 'errorLoadingRecords')),
              trailing: IconButton(
                tooltip: S.t(context, 'retry'),
                onPressed: () {
                  ref.read(refreshProvider.notifier).refresh();
                  ref.read(waterIntakeRefreshProvider.notifier).refresh();
                },
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(S.t(context, 'healthReports'))),
                ],
              ),
            ),
          );
        }
        return _HealthReportsSummaryCard(
          data: snapshot.data!,
          onOpenReports: () => _openDashboardReports(context),
          onOpenHistory: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const HistoryPage()),
          ),
          onOpenFeature: (key) => _openHealthReportFeature(context, ref, key),
        );
      },
    );
  }
}

void _openDashboardReports(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ReportsPage()),
  );
}

void _openHealthReportFeature(
  BuildContext context,
  WidgetRef ref,
  String featureKey,
) {
  final feature = healthFeature(featureKey);
  if (featureKey == 'weight_bmi' || featureKey == 'health_reports') {
    _openEnabledFeature(context, ref, feature);
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => HealthFeatureRecordsPage(feature: feature),
    ),
  );
}

class _HealthReportLineData {
  const _HealthReportLineData({
    required this.title,
    required this.detail,
    required this.icon,
    required this.featureKey,
  });

  final String title;
  final String detail;
  final IconData icon;
  final String featureKey;
}

class _HealthReportsSummaryCard extends StatefulWidget {
  const _HealthReportsSummaryCard({
    required this.data,
    required this.onOpenReports,
    required this.onOpenHistory,
    required this.onOpenFeature,
  });

  final _HealthReportsDashboardData data;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenHistory;
  final ValueChanged<String> onOpenFeature;

  @override
  State<_HealthReportsSummaryCard> createState() =>
      _HealthReportsSummaryCardState();
}

class _HealthReportsSummaryCardState extends State<_HealthReportsSummaryCard> {
  bool _showMore = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = _categoryColor(context, HealthFeatureCategory.reports);
    final data = widget.data;
    final weekRange =
        '${localizedDateFormat(context, 'd MMM').format(data.weekStart)} – '
        '${localizedDateFormat(context, 'd MMM').format(data.weekEnd)}';
    final medicationDetail = data.expectedDoses == 0
        ? S.t(context, 'reportsNoDosesToday')
        : S
              .t(context, 'reportsDosesTakenOfTotal')
              .replaceFirst('{taken}', '${data.takenDoses}')
              .replaceFirst('{expected}', '${data.expectedDoses}');
    final labDetail = data.labReports.isEmpty
        ? S.t(context, 'reportsNoLabReports')
        : _reportRecordCountText(context, data.labReports.length);
    final visibleLines = [
      _HealthReportLineData(
        title: S.t(context, 'medicationAdherence'),
        detail: medicationDetail,
        icon: Icons.medication_rounded,
        featureKey: 'dose_history',
      ),
      _HealthReportLineData(
        title: S.t(context, 'waterIntake'),
        detail: S
            .t(context, 'reportsWaterToday')
            .replaceFirst('{amount}', '${data.waterMlToday}'),
        icon: Icons.water_drop_outlined,
        featureKey: 'water_report',
      ),
      _HealthReportLineData(
        title: S.t(context, 'reportVitals'),
        detail: _healthReportVitalSummary(context, data.vitals),
        icon: Icons.favorite_border_rounded,
        featureKey: 'health_vitals',
      ),
      _HealthReportLineData(
        title: S.t(context, 'reportLabReports'),
        detail: labDetail,
        icon: Icons.science_outlined,
        featureKey: 'document_vault',
      ),
    ];
    final bmiDetail = data.bmi == null
        ? S.t(context, 'reportsNoBodyMeasures')
        : '${S.t(context, 'bmiLabel')} ${data.bmi!.toStringAsFixed(1)}'
              '${data.weightKg == null ? '' : ' · ${S.t(context, 'weight')} ${data.weightKg!.toStringAsFixed(1)} kg'}';
    final extraLines = [
      _HealthReportLineData(
        title: S.t(context, 'bmiTitle'),
        detail: bmiDetail,
        icon: Icons.monitor_weight_outlined,
        featureKey: 'weight_bmi',
      ),
      _reportRecordLine(
        context,
        data,
        featureKey: 'prescription_locker',
        icon: Icons.description_outlined,
      ),
      _reportRecordLine(
        context,
        data,
        featureKey: 'health_journal',
        icon: Icons.edit_note_rounded,
      ),
      _reportRecordLine(
        context,
        data,
        featureKey: 'appointments',
        icon: Icons.event_available_outlined,
      ),
      _reportRecordLine(
        context,
        data,
        featureKey: 'sleep_tracker',
        icon: Icons.bedtime_outlined,
      ),
      _reportRecordLine(
        context,
        data,
        featureKey: 'meal_diary',
        icon: Icons.restaurant_outlined,
      ),
      _reportRecordLine(
        context,
        data,
        featureKey: 'vaccinations',
        icon: Icons.vaccines_outlined,
      ),
      _reportRecordLine(
        context,
        data,
        featureKey: 'medical_expenses',
        icon: Icons.receipt_long_outlined,
      ),
    ];
    final allLines = _showMore
        ? [...visibleLines, ...extraLines]
        : visibleLines;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: widget.onOpenReports,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        Icons.analytics_rounded,
                        size: 34,
                        color: accent,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 58,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      color: scheme.outlineVariant,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.t(context, 'healthReports'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            S.t(context, 'reportsManagement'),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(22),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final waterMetric = _ReportAtAGlanceItem(
                    icon: Icons.water_drop_outlined,
                    value: '${data.waterMlToday} ml',
                    detail: S.t(context, 'reportsWaterLoggedToday'),
                    accent: accent,
                  );
                  final weekMetric = _ReportAtAGlanceItem(
                    icon: Icons.calendar_month_outlined,
                    value: weekRange,
                    detail: S.t(context, 'thisWeek'),
                    accent: accent,
                    fitValueToWidth: true,
                  );
                  if (constraints.maxWidth < 260) {
                    return Column(
                      children: [
                        waterMetric,
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Divider(
                            height: 1,
                            color: accent.withValues(alpha: .2),
                          ),
                        ),
                        weekMetric,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: waterMetric),
                      Container(
                        width: 1,
                        height: 62,
                        margin: const EdgeInsets.symmetric(horizontal: 11),
                        color: accent.withValues(alpha: .2),
                      ),
                      Expanded(child: weekMetric),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            for (var index = 0; index < allLines.length; index++) ...[
              _HealthReportSummaryRow(
                item: allLines[index],
                accent: accent,
                onTap: () {
                  final featureKey = allLines[index].featureKey;
                  if (featureKey == 'dose_history') {
                    widget.onOpenHistory();
                  } else if (featureKey == 'water_report') {
                    widget.onOpenReports();
                  } else {
                    widget.onOpenFeature(featureKey);
                  }
                },
              ),
              if (index != allLines.length - 1)
                Divider(height: 1, color: scheme.outlineVariant),
            ],
            const SizedBox(height: 5),
            TextButton.icon(
              onPressed: () => setState(() => _showMore = !_showMore),
              icon: Icon(
                _showMore
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
              ),
              label: Text(
                S.t(context, _showMore ? 'reportsShowLess' : 'reportsShowMore'),
              ),
              style: TextButton.styleFrom(
                foregroundColor: accent,
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

_HealthReportLineData _reportRecordLine(
  BuildContext context,
  _HealthReportsDashboardData data, {
  required String featureKey,
  required IconData icon,
}) {
  final feature = healthFeature(featureKey);
  final summary = data.recordSummaries[featureKey];
  final count = (summary?['record_count'] as num?)?.toInt() ?? 0;
  return _HealthReportLineData(
    title: S.t(context, feature.nameKey),
    detail: _reportRecordCountText(context, count),
    icon: icon,
    featureKey: featureKey,
  );
}

String _reportRecordCountText(BuildContext context, int count) {
  if (count <= 0) return S.t(context, 'reportsNoRecords');
  return S
      .t(context, 'dashboardRecordCount')
      .replaceFirst('{count}', '$count')
      .replaceFirst(
        '{record_label}',
        S.t(
          context,
          count == 1 ? 'dashboardRecordSingular' : 'dashboardRecordPlural',
        ),
      )
      .replaceFirst('{date}', '');
}

String _healthReportVitalSummary(
  BuildContext context,
  List<Map<String, Object?>> records,
) {
  if (records.isEmpty) return S.t(context, 'reportsNoVitals');
  final record = records.first;
  final category = record['category'] as String? ?? '';
  final savedTitle = (record['title'] as String? ?? '').trim();
  final title = savedTitle.isNotEmpty
      ? savedTitle
      : S.t(context, category.isEmpty ? 'healthVitalsTracker' : category);
  final value = (record['value'] as num?)?.toDouble();
  if (value == null || !value.isFinite) return title;
  final secondary = (record['secondary_value'] as num?)?.toDouble();
  final valueText =
      category == 'bloodPressure' && secondary != null && secondary.isFinite
      ? '${value.toStringAsFixed(0)}/${secondary.toStringAsFixed(0)} mmHg'
      : '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)} ${_recordUnit('health_vitals', category)}'
            .trim();
  return '$title · $valueText';
}

class _ReportAtAGlanceItem extends StatelessWidget {
  const _ReportAtAGlanceItem({
    required this.icon,
    required this.value,
    required this.detail,
    required this.accent,
    this.fitValueToWidth = false,
  });

  final IconData icon;
  final String value;
  final String detail;
  final Color accent;
  final bool fitValueToWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: accent, size: 35),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fitValueToWidth)
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    alignment: AlignmentDirectional.centerStart,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      maxLines: 1,
                      softWrap: false,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ),
                )
              else
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
              const SizedBox(height: 3),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HealthReportSummaryRow extends StatelessWidget {
  const _HealthReportSummaryRow({
    required this.item,
    required this.accent,
    required this.onTap,
  });

  final _HealthReportLineData item;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Icon(item.icon, color: accent, size: 27),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class MedicineCabinetQuickAccess extends ConsumerWidget {
  const MedicineCabinetQuickAccess({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final revision = ref.watch(refreshProvider);
    final memberId = ref.watch(selectedMemberProvider);
    final db = ref.read(databaseProvider);
    final future = () async {
      final settings = await db.healthFeatureSettings();
      if (!healthFeature('medicine_cabinet').core &&
          settings['medicine_cabinet'] != true) {
        return null;
      }
      return _loadMedicineCabinetDashboardData(db, memberId);
    }();

    return FutureBuilder<_MedicineCabinetDashboardData?>(
      key: ValueKey('medicine-cabinet-dashboard-$memberId-$revision'),
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(S.t(context, 'medicineCabinet')),
              subtitle: Text(S.t(context, 'errorLoadingRecords')),
              trailing: IconButton(
                tooltip: S.t(context, 'retry'),
                onPressed: () => ref.read(refreshProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(S.t(context, 'medicineCabinet'))),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data;
        if (data == null) return const SizedBox.shrink();
        return _MedicineCabinetSummaryCard(
          data: data,
          onOpen: () async {
            await Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const MedicinesPage()),
            );
            if (context.mounted) {
              ref.read(refreshProvider.notifier).refresh();
            }
          },
        );
      },
    );
  }
}

class _MedicineCabinetSummaryCard extends StatelessWidget {
  const _MedicineCabinetSummaryCard({
    required this.data,
    required this.onOpen,
    this.dragIndex,
    this.showDragHandle = false,
  });

  final _MedicineCabinetDashboardData data;
  final VoidCallback onOpen;
  final int? dragIndex;
  final bool showDragHandle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = DateUtils.dateOnly(DateTime.now());
    final nextExpiry = data.nextExpiryDate;
    final expiredOnly = nextExpiry == null && data.firstExpiredDate != null;
    final expiryDate = nextExpiry ?? data.firstExpiredDate;
    final expiryMedicine = nextExpiry != null
        ? data.nextExpiryMedicine
        : data.firstExpiredMedicine;
    final needsAttention =
        expiredOnly ||
        (expiryDate != null && expiryDate.difference(today).inDays <= 30);
    final expiryTitle = expiredOnly
        ? S.t(context, 'cabinetExpiredStatus')
        : S.t(context, 'cabinetNextExpiry');
    final expiryDescription = data.medicineCount == 0
        ? S.t(context, 'cabinetNoMedicinesShort')
        : data.trackedMedicineCount == 0
        ? S.t(context, 'cabinetExpiryTrackingOff')
        : expiryMedicine ?? S.t(context, 'cabinetExpiryNone');

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardFeatureHeader(
              icon: Icons.medication_rounded,
              title: S.t(context, 'medicineCabinet'),
              subtitle: S.t(context, 'medicineRecords'),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(22),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final metric = _CabinetSummaryMetric(
                    icon: Icons.medication_outlined,
                    value: '${data.trackedMedicineCount}',
                    label: S.t(context, 'cabinetTrackedLabel'),
                  );
                  final expiry = _CabinetExpirySummary(
                    title: expiryTitle,
                    description: expiryDescription,
                    date: expiryDate,
                    needsAttention: needsAttention,
                  );
                  if (constraints.maxWidth < 260) {
                    return Column(
                      children: [
                        metric,
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Divider(
                            height: 1,
                            color: scheme.primary.withValues(alpha: .16),
                          ),
                        ),
                        expiry,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: metric),
                      Container(
                        width: 1,
                        height: 76,
                        margin: const EdgeInsets.symmetric(horizontal: 11),
                        color: scheme.primary.withValues(alpha: .18),
                      ),
                      Expanded(child: expiry),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: scheme.outlineVariant),
            InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: [
                    Icon(Icons.medication_outlined, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        S.t(context, 'dashboardManageCabinet'),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: scheme.primary),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthVitalsSummaryCard extends StatelessWidget {
  const _HealthVitalsSummaryCard({
    required this.records,
    required this.recordCount,
    required this.onAddReading,
    required this.onOpenHistory,
    this.dragIndex,
    this.showDragHandle = false,
  });

  final List<Map<String, Object?>> records;
  final int recordCount;
  final VoidCallback onAddReading;
  final VoidCallback onOpenHistory;
  final int? dragIndex;
  final bool showDragHandle;

  static const _metrics = <({String key, String label, IconData icon})>[
    (
      key: 'bloodPressure',
      label: 'bloodPressure',
      icon: Icons.favorite_rounded,
    ),
    (key: 'bloodSugar', label: 'bloodSugar', icon: Icons.water_drop_rounded),
    (key: 'heartRate', label: 'heartRate', icon: Icons.favorite_border_rounded),
    (
      key: 'bodyTemperature',
      label: 'vitalsBodyTemp',
      icon: Icons.thermostat_rounded,
    ),
    (key: 'oxygenLevel', label: 'vitalsSpo2', icon: Icons.air_rounded),
    (key: 'weight', label: 'weight', icon: Icons.monitor_weight_rounded),
  ];

  Map<String, Map<String, Object?>> get _latestByCategory {
    final latest = <String, Map<String, Object?>>{};
    for (final record in records) {
      final category = record['category'] as String?;
      if (category != null) latest.putIfAbsent(category, () => record);
    }
    return latest;
  }

  String _valueText(Map<String, Object?> record, String category) {
    final value = (record['value'] as num?)?.toDouble();
    if (value == null || !value.isFinite) return '';
    final primary = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    final secondary = (record['secondary_value'] as num?)?.toDouble();
    final reading =
        category == 'bloodPressure' && secondary != null && secondary.isFinite
        ? '$primary/${secondary == secondary.roundToDouble() ? secondary.toStringAsFixed(0) : secondary.toStringAsFixed(1)}'
        : primary;
    return '$reading ${_recordUnit('health_vitals', category)}'.trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final latest = _latestByCategory;
    final hasReadings = recordCount > 0;
    final palette = <Color>[
      scheme.error,
      scheme.tertiary,
      scheme.secondary,
      scheme.primary,
      scheme.tertiary,
      scheme.primary,
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardFeatureHeader(
              icon: Icons.monitor_heart_rounded,
              title: S.t(context, 'healthVitalsTracker'),
              subtitle: S.t(context, 'vitalsDashboardSubtitle'),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
              trailing: IconButton(
                tooltip: S.t(context, 'vitalsViewHistory'),
                onPressed: onOpenHistory,
                style: IconButton.styleFrom(
                  foregroundColor: scheme.primary,
                  backgroundColor: scheme.primaryContainer.withValues(
                    alpha: .45,
                  ),
                ),
                icon: const Icon(Icons.bar_chart_rounded),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 620 ? 6 : 3;
                final tileHeight = hasReadings ? 112.0 : 100.0;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _metrics.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    mainAxisExtent: tileHeight,
                  ),
                  itemBuilder: (context, index) {
                    final metric = _metrics[index];
                    final accent = palette[index];
                    final record = latest[metric.key];
                    final value = record == null
                        ? ''
                        : _valueText(record, metric.key);
                    return Container(
                      padding: const EdgeInsets.fromLTRB(5, 9, 5, 8),
                      decoration: BoxDecoration(
                        color: Color.lerp(scheme.surface, accent, .11),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: accent.withValues(alpha: .12),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(metric.icon, size: 27, color: accent),
                          const SizedBox(height: 5),
                          Text(
                            S.t(context, metric.label),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                              height: 1.12,
                            ),
                          ),
                          if (value.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              value,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: .34),
                borderRadius: BorderRadius.circular(20),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final message = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasReadings
                            ? S
                                  .t(
                                    context,
                                    recordCount == 1
                                        ? 'vitalsReadingSaved'
                                        : 'vitalsReadingsSaved',
                                  )
                                  .replaceFirst('{count}', '$recordCount')
                            : S.t(context, 'vitalsNoReadings'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasReadings
                            ? S.t(context, 'vitalsDashboardActiveHint')
                            : S.t(context, 'vitalsAddFirstHint'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.25,
                        ),
                      ),
                    ],
                  );
                  final button = FilledButton.icon(
                    onPressed: onAddReading,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(S.t(context, 'vitalsAddReading')),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  );
                  if (constraints.maxWidth < 390) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: scheme.surface.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                hasReadings
                                    ? Icons.insights_rounded
                                    : Icons.show_chart_rounded,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: message),
                          ],
                        ),
                        const SizedBox(height: 10),
                        button,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          hasReadings
                              ? Icons.insights_rounded
                              : Icons.show_chart_rounded,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(child: message),
                      const SizedBox(width: 12),
                      button,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthJournalSummaryCard extends StatelessWidget {
  const _HealthJournalSummaryCard({
    required this.records,
    required this.recordCount,
    required this.onAddNote,
    required this.onOpenJournal,
    this.dragIndex,
    this.showDragHandle = false,
  });

  final List<Map<String, Object?>> records;
  final int recordCount;
  final VoidCallback onAddNote;
  final VoidCallback onOpenJournal;
  final int? dragIndex;
  final bool showDragHandle;

  static const _categories = <({String key, String label, IconData icon})>[
    (
      key: 'symptoms',
      label: 'symptoms',
      icon: Icons.sentiment_dissatisfied_rounded,
    ),
    (key: 'pain', label: 'pain', icon: Icons.bolt_rounded),
    (key: 'sleepNote', label: 'sleepNote', icon: Icons.bedtime_rounded),
    (key: 'mood', label: 'mood', icon: Icons.sentiment_satisfied_alt_rounded),
    (key: 'energy', label: 'energy', icon: Icons.bolt_rounded),
  ];

  Map<String, Map<String, Object?>> get _latestByCategory {
    final latest = <String, Map<String, Object?>>{};
    for (final record in records) {
      final category = record['category'] as String?;
      if (category != null) latest.putIfAbsent(category, () => record);
    }
    return latest;
  }

  String _latestText(BuildContext context, Map<String, Object?> record) {
    final title = (record['title'] as String? ?? '').trim();
    if (title.isNotEmpty) return title;
    final note = (record['note'] as String? ?? '').trim();
    if (note.isNotEmpty) return note;
    return S.t(context, 'featureNoData');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final latest = _latestByCategory;
    final hasNotes = recordCount > 0;
    const palette = <Color>[
      Color(0xFFEF5D73),
      Color(0xFFF39A45),
      Color(0xFF238AE6),
      Color(0xFFA34ED0),
      Color(0xFF16A75C),
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardFeatureHeader(
              icon: Icons.menu_book_rounded,
              title: S.t(context, 'healthJournal'),
              subtitle: S.t(context, 'journalDashboardSubtitle'),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
              trailing: IconButton(
                tooltip: S.t(context, 'journalViewEntries'),
                onPressed: onOpenJournal,
                style: IconButton.styleFrom(
                  foregroundColor: scheme.primary,
                  backgroundColor: scheme.primaryContainer.withValues(
                    alpha: .45,
                  ),
                ),
                icon: const Icon(Icons.bar_chart_rounded),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                // The reference dashboard keeps all five journal categories
                // in one compact row on phones as well as larger screens.
                final columns = _categories.length;
                final tileHeight = hasNotes ? 120.0 : 104.0;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _categories.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 8,
                    mainAxisExtent: tileHeight,
                  ),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final accent = palette[index];
                    final record = latest[category.key];
                    final latestText = record == null
                        ? ''
                        : _latestText(context, record);
                    return Container(
                      padding: const EdgeInsets.fromLTRB(2, 9, 2, 8),
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          scheme.surface,
                          accent,
                          theme.brightness == Brightness.dark ? .16 : .10,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: accent.withValues(alpha: .16),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(category.icon, size: 25, color: accent),
                          const SizedBox(height: 5),
                          Text(
                            S.t(context, category.label),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurface,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              height: 1.12,
                            ),
                          ),
                          if (latestText.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              latestText,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 9,
                                height: 1.08,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: .34),
                borderRadius: BorderRadius.circular(20),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final message = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasNotes
                            ? S
                                  .t(
                                    context,
                                    recordCount == 1
                                        ? 'journalNoteSaved'
                                        : 'journalNotesSaved',
                                  )
                                  .replaceFirst('{count}', '$recordCount')
                            : S.t(context, 'journalNoNotes'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasNotes
                            ? S.t(context, 'journalPrivateHint')
                            : S.t(context, 'journalAddFirstHint'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.25,
                        ),
                      ),
                    ],
                  );
                  final button = FilledButton.icon(
                    onPressed: onAddNote,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(S.t(context, 'journalAddNote')),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  );
                  if (constraints.maxWidth < 390) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: scheme.surface.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                hasNotes
                                    ? Icons.auto_graph_rounded
                                    : Icons.show_chart_rounded,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: message),
                          ],
                        ),
                        const SizedBox(height: 10),
                        button,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          hasNotes
                              ? Icons.auto_graph_rounded
                              : Icons.show_chart_rounded,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(child: message),
                      const SizedBox(width: 12),
                      button,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrescriptionLockerSummaryCard extends StatelessWidget {
  const _PrescriptionLockerSummaryCard({
    required this.prescriptionRecords,
    required this.documentRecords,
    required this.recordCount,
    required this.onAddPrescription,
    required this.onOpenLocker,
    required this.onOpenCategory,
    this.dragIndex,
    this.showDragHandle = false,
  });

  final List<Map<String, Object?>> prescriptionRecords;
  final List<Map<String, Object?>> documentRecords;
  final int recordCount;
  final VoidCallback onAddPrescription;
  final VoidCallback onOpenLocker;
  final ValueChanged<String> onOpenCategory;
  final int? dragIndex;
  final bool showDragHandle;

  static const _categories = <({String key, String label, IconData icon})>[
    (
      key: 'prescriptions',
      label: 'lockerPrescriptions',
      icon: Icons.description_outlined,
    ),
    (
      key: 'labReports',
      label: 'lockerLabReports',
      icon: Icons.science_outlined,
    ),
    (
      key: 'medicalRecords',
      label: 'lockerMedicalRecords',
      icon: Icons.medical_information_outlined,
    ),
    (
      key: 'scansDocuments',
      label: 'lockerScansDocuments',
      icon: Icons.image_outlined,
    ),
  ];

  static const _palette = <Color>[
    Color(0xFF18A788),
    Color(0xFF238AE6),
    Color(0xFFF39A45),
    Color(0xFFA34ED0),
  ];

  List<Map<String, Object?>> _recordsFor(String category) {
    final aliases = switch (category) {
      'prescriptions' => const {'prescriptions', 'prescription'},
      'labReports' => const {'labReports', 'labReport'},
      'medicalRecords' => const {'medicalRecords', 'otherDocument'},
      'scansDocuments' => const {'scansDocuments', 'imaging'},
      _ => const <String>{},
    };
    return [
      ...prescriptionRecords,
      ...documentRecords,
    ].where((record) => aliases.contains(record['category'])).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasRecords = recordCount > 0;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardFeatureHeader(
              icon: Icons.folder_special_rounded,
              title: S.t(context, 'prescriptionLocker'),
              subtitle: S.t(context, 'lockerDashboardSubtitle'),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
              trailing: IconButton(
                tooltip: S.t(context, 'lockerViewRecords'),
                onPressed: onOpenLocker,
                style: IconButton.styleFrom(
                  foregroundColor: scheme.primary,
                  backgroundColor: scheme.primaryContainer.withValues(
                    alpha: .45,
                  ),
                ),
                icon: const Icon(Icons.bar_chart_rounded),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                // Keep all four locker categories visible together, matching
                // the compact category strip used in the dashboard reference.
                const columns = 4;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _categories.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 112,
                  ),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final color = _palette[index];
                    final count = _recordsFor(category.key).length;
                    return Material(
                      color: Color.lerp(
                        scheme.surface,
                        color,
                        theme.brightness == Brightness.dark ? .16 : .10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: color.withValues(alpha: .16)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onOpenCategory(category.key),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(3, 9, 3, 8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(category.icon, size: 28, color: color),
                              const SizedBox(height: 5),
                              Text(
                                S.t(context, category.label),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurface,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  height: 1.12,
                                ),
                              ),
                              if (count > 0) ...[
                                const SizedBox(height: 3),
                                Text(
                                  S
                                      .t(
                                        context,
                                        count == 1
                                            ? 'lockerOneItemSaved'
                                            : 'lockerItemsSaved',
                                      )
                                      .replaceFirst('{count}', '$count'),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: color,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: .34),
                borderRadius: BorderRadius.circular(20),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final message = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasRecords
                            ? S
                                  .t(
                                    context,
                                    recordCount == 1
                                        ? 'lockerOneRecordSaved'
                                        : 'lockerRecordsSaved',
                                  )
                                  .replaceFirst('{count}', '$recordCount')
                            : S.t(context, 'lockerNoRecords'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasRecords
                            ? S.t(context, 'lockerSavedHint')
                            : S.t(context, 'lockerAddFirstHint'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.25,
                        ),
                      ),
                    ],
                  );
                  final button = FilledButton.icon(
                    onPressed: onAddPrescription,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(S.t(context, 'lockerAddPrescription')),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  );
                  if (constraints.maxWidth < 390) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: scheme.surface.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                hasRecords
                                    ? Icons.folder_copy_outlined
                                    : Icons.insert_drive_file_outlined,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: message),
                          ],
                        ),
                        const SizedBox(height: 10),
                        button,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          hasRecords
                              ? Icons.folder_copy_outlined
                              : Icons.insert_drive_file_outlined,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(child: message),
                      const SizedBox(width: 12),
                      button,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicalDocumentVaultSummaryCard extends StatelessWidget {
  const _MedicalDocumentVaultSummaryCard({
    required this.records,
    required this.onAddDocument,
    required this.onOpenVault,
    required this.onOpenCategory,
    this.dragIndex,
    this.showDragHandle = false,
  });

  final List<Map<String, Object?>> records;
  final VoidCallback onAddDocument;
  final VoidCallback onOpenVault;
  final ValueChanged<String> onOpenCategory;
  final int? dragIndex;
  final bool showDragHandle;

  static const _categories =
      <({String key, String label, IconData icon, Color color})>[
        (
          key: 'labReport',
          label: 'lockerLabReports',
          icon: Icons.science_outlined,
          color: Color(0xFF238AE6),
        ),
        (
          key: 'otherDocument',
          label: 'lockerMedicalRecords',
          icon: Icons.medical_information_outlined,
          color: Color(0xFFF39A45),
        ),
        (
          key: 'imaging',
          label: 'lockerScansDocuments',
          icon: Icons.image_outlined,
          color: Color(0xFFA34ED0),
        ),
      ];

  int _countFor(String category) {
    final aliases = switch (category) {
      'labReport' => const {'labReport', 'labReports'},
      'otherDocument' => const {'otherDocument', 'medicalRecords'},
      'imaging' => const {'imaging', 'scansDocuments'},
      _ => {category},
    };
    return records
        .where((record) => aliases.contains(record['category']))
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasDocuments = records.isNotEmpty;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardFeatureHeader(
              icon: Icons.folder_copy_rounded,
              title: S.t(context, 'documentVault'),
              subtitle: S.t(context, 'documentVaultDashboardSubtitle'),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
              trailing: IconButton(
                tooltip: S.t(context, 'documentVaultViewRecords'),
                onPressed: onOpenVault,
                style: IconButton.styleFrom(
                  foregroundColor: scheme.primary,
                  backgroundColor: scheme.primaryContainer.withValues(
                    alpha: .4,
                  ),
                  shape: RoundedRectangleBorder(
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: .14),
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.bar_chart_rounded),
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 290 ? 3 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _categories.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 112,
                  ),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final count = _countFor(category.key);
                    return Material(
                      color: Color.lerp(
                        scheme.surface,
                        category.color,
                        theme.brightness == Brightness.dark ? .16 : .10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: category.color.withValues(alpha: .18),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onOpenCategory(category.key),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 8, 6, 7),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                category.icon,
                                size: 27,
                                color: category.color,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                S.t(context, category.label),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurface,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  height: 1.12,
                                ),
                              ),
                              if (count > 0) ...[
                                const SizedBox(height: 3),
                                Text(
                                  S
                                      .t(
                                        context,
                                        count == 1
                                            ? 'lockerOneItemSaved'
                                            : 'lockerItemsSaved',
                                      )
                                      .replaceFirst('{count}', '$count'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: category.color,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: .34),
                borderRadius: BorderRadius.circular(20),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final message = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasDocuments
                            ? S
                                  .t(
                                    context,
                                    records.length == 1
                                        ? 'documentVaultOneSaved'
                                        : 'documentVaultManySaved',
                                  )
                                  .replaceFirst('{count}', '${records.length}')
                            : S.t(context, 'documentVaultNoRecords'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        S.t(
                          context,
                          hasDocuments
                              ? 'documentVaultSavedHint'
                              : 'documentVaultAddFirstHint',
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.25,
                        ),
                      ),
                    ],
                  );
                  final button = FilledButton.icon(
                    onPressed: onAddDocument,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(S.t(context, 'documentVaultAddDocument')),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  );
                  if (constraints.maxWidth < 390) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: scheme.surface.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                hasDocuments
                                    ? Icons.folder_copy_outlined
                                    : Icons.insert_drive_file_outlined,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: message),
                          ],
                        ),
                        const SizedBox(height: 10),
                        button,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          hasDocuments
                              ? Icons.folder_copy_outlined
                              : Icons.insert_drive_file_outlined,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(child: message),
                      const SizedBox(width: 12),
                      button,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmergencyHealthDashboardCard extends StatelessWidget {
  const _EmergencyHealthDashboardCard({
    required this.records,
    required this.onOpenCard,
    required this.onAddDetails,
    required this.onCall,
    this.dragIndex,
    this.showDragHandle = false,
  });

  final List<Map<String, Object?>> records;
  final VoidCallback onOpenCard;
  final VoidCallback onAddDetails;
  final ValueChanged<String> onCall;
  final int? dragIndex;
  final bool showDragHandle;

  String _value(
    BuildContext context,
    Map<String, Object?> metadata,
    String key, {
    String? noneKnownKey,
  }) {
    final value = metadata[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) return value;
    if (noneKnownKey != null && metadata[noneKnownKey] == true) {
      return S.t(context, switch (key) {
        'allergies' => 'noKnownAllergies',
        'conditions' => 'noKnownConditions',
        'medicines' => 'noCurrentMedicines',
        _ => 'notProvided',
      });
    }
    return S.t(context, 'notProvided');
  }

  String _recordSummary(BuildContext context, Map<String, Object?>? record) {
    if (record == null) return S.t(context, 'emergencyDashboardNoDetails');
    final count = records.length;
    final updatedAt = DateTime.tryParse(record['recorded_at'] as String? ?? '')
        ?.toLocal();
    final date = updatedAt == null
        ? ''
        : S
              .t(context, 'dashboardUpdatedDate')
              .replaceFirst(
                '{date}',
                localizedDateFormat(context, 'd MMM').format(updatedAt),
              );
    return S
        .t(context, 'dashboardRecordCount')
        .replaceFirst('{count}', '$count')
        .replaceFirst(
          '{record_label}',
          S.t(
            context,
            count == 1 ? 'dashboardRecordSingular' : 'dashboardRecordPlural',
          ),
        )
        .replaceFirst('{date}', date);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final record = records.isEmpty ? null : records.first;
    final metadata = record == null
        ? const <String, Object?>{}
        : _recordMetadata(record);
    final allergiesNoneKnown = metadata['allergies_none_known'] == true;
    final conditionsNoneKnown = metadata['conditions_none_known'] == true;
    final medicinesNoneKnown = metadata['medicines_none_known'] == true;
    final contacts = (metadata['contacts'] as String? ?? '').trim();
    final phone = _emergencyPhoneNumber(contacts);
    final cardAction = record == null ? onAddDetails : onOpenCard;
    final cardActionLabel = record == null
        ? S.t(context, 'emergencyAddDetails')
        : S.t(context, 'emergencyViewCard');
    final tileData =
        <
          ({
            IconData icon,
            Color color,
            String title,
            String value,
            bool positive,
            bool prominent,
          })
        >[
          (
            icon: Icons.water_drop_outlined,
            color: scheme.error,
            title: S.t(context, 'bloodGroup'),
            value: _value(context, metadata, 'blood_group'),
            positive: false,
            prominent: true,
          ),
          (
            icon: Icons.coronavirus_outlined,
            color: const Color(0xFF9A63D8),
            title: S.t(context, 'allergies'),
            value: _value(
              context,
              metadata,
              'allergies',
              noneKnownKey: 'allergies_none_known',
            ),
            positive:
                allergiesNoneKnown &&
                (metadata['allergies'] as String? ?? '').trim().isEmpty,
            prominent: false,
          ),
          (
            icon: Icons.monitor_heart_outlined,
            color: scheme.tertiary,
            title: S.t(context, 'conditions'),
            value: _value(
              context,
              metadata,
              'conditions',
              noneKnownKey: 'conditions_none_known',
            ),
            positive:
                conditionsNoneKnown &&
                (metadata['conditions'] as String? ?? '').trim().isEmpty,
            prominent: false,
          ),
          (
            icon: Icons.medication_outlined,
            color: const Color(0xFF4D91D9),
            title: S.t(context, 'currentMedicines'),
            value: _value(
              context,
              metadata,
              'medicines',
              noneKnownKey: 'medicines_none_known',
            ),
            positive:
                medicinesNoneKnown &&
                (metadata['medicines'] as String? ?? '').trim().isEmpty,
            prominent: false,
          ),
        ];

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardFeatureHeader(
              icon: Icons.emergency_rounded,
              leadingVisual: Icon(
                Icons.emergency_rounded,
                size: 30,
                color: scheme.error,
              ),
              title: S.t(context, 'emergencyHealthCard'),
              subtitle: S.t(context, 'emergencyDashboardSubtitle'),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
              trailing: IconButton(
                tooltip: S.t(context, 'emergencyViewCard'),
                onPressed: onOpenCard,
                style: IconButton.styleFrom(
                  foregroundColor: scheme.primary,
                  backgroundColor: scheme.primaryContainer.withValues(
                    alpha: .4,
                  ),
                  shape: RoundedRectangleBorder(
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: .14),
                    ),
                    borderRadius: BorderRadius.circular(19),
                  ),
                ),
                icon: const Icon(Icons.bar_chart_rounded),
              ),
            ),
            const SizedBox(height: 15),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 620 ? 4 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tileData.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 122,
                  ),
                  itemBuilder: (context, index) {
                    final item = tileData[index];
                    return _EmergencyHealthDashboardTile(
                      icon: item.icon,
                      color: item.color,
                      title: item.title,
                      value: item.value,
                      positive: item.positive,
                      prominent: item.prominent,
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
              decoration: BoxDecoration(
                color: Color.lerp(
                  scheme.surface,
                  const Color(0xFF4D91D9),
                  theme.brightness == Brightness.dark ? .16 : .09,
                ),
                borderRadius: BorderRadius.circular(19),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: .72),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.people_alt_outlined,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.t(context, 'emergencyContact'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          contacts.isEmpty
                              ? S.t(context, 'notProvided')
                              : contacts,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: S.t(context, 'callEmergencyContact'),
                    onPressed: phone == null ? null : () => onCall(phone),
                    icon: const Icon(Icons.call_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final summary = Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.calendar_month_outlined,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        _recordSummary(context, record),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                );
                final button = FilledButton.icon(
                  onPressed: cardAction,
                  icon: Icon(
                    record == null
                        ? Icons.add_rounded
                        : Icons.visibility_outlined,
                  ),
                  label: Text(cardActionLabel),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                );
                if (constraints.maxWidth < 390) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [summary, const SizedBox(height: 9), button],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: summary),
                    const SizedBox(width: 10),
                    button,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EmergencyHealthDashboardTile extends StatelessWidget {
  const _EmergencyHealthDashboardTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.positive,
    required this.prominent,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final bool positive;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 210;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            color: Color.lerp(
              scheme.surface,
              color,
              theme.brightness == Brightness.dark ? .16 : .09,
            ),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: color.withValues(alpha: .12)),
          ),
          child: compact
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: color, size: 25),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (positive)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.max,
                          children: [
                            Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                value,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style:
                            (prominent
                                    ? theme.textTheme.titleLarge
                                    : theme.textTheme.bodyMedium)
                                ?.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                ),
                      ),
                  ],
                )
              : Row(
                  children: [
                    Icon(icon, color: color, size: 28),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (positive)
                            Text(
                              value,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          else
                            Text(
                              value,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  (prominent
                                          ? theme.textTheme.titleLarge
                                          : theme.textTheme.bodyMedium)
                                      ?.copyWith(
                                        color: scheme.onSurface,
                                        fontWeight: FontWeight.w800,
                                        height: 1.1,
                                      ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _AppointmentManagerSummaryCard extends StatelessWidget {
  const _AppointmentManagerSummaryCard({
    required this.records,
    required this.onAddAppointment,
    required this.onOpenAppointments,
    required this.onOpenCategory,
    this.dragIndex,
    this.showDragHandle = false,
  });

  final List<Map<String, Object?>> records;
  final VoidCallback onAddAppointment;
  final VoidCallback onOpenAppointments;
  final ValueChanged<String> onOpenCategory;
  final int? dragIndex;
  final bool showDragHandle;

  static const _categories =
      <({String key, String label, IconData icon, Color color})>[
        (
          key: 'appointments',
          label: 'appointmentTileAppointments',
          icon: Icons.event_available_outlined,
          color: Color(0xFF18A788),
        ),
        (
          key: 'doctors',
          label: 'appointmentTileDoctors',
          icon: Icons.medical_services_outlined,
          color: Color(0xFF238AE6),
        ),
        (
          key: 'clinics',
          label: 'appointmentTileClinics',
          icon: Icons.local_hospital_outlined,
          color: Color(0xFFF39A45),
        ),
        (
          key: 'reminders',
          label: 'appointmentTileReminders',
          icon: Icons.notifications_active_outlined,
          color: Color(0xFFA34ED0),
        ),
      ];

  Map<String, Object?> _metadata(Map<String, Object?> record) {
    try {
      final decoded = jsonDecode(record['metadata'] as String? ?? '{}');
      return decoded is Map ? Map<String, Object?>.from(decoded) : const {};
    } catch (_) {
      return const {};
    }
  }

  int _countFor(String category) {
    switch (category) {
      case 'appointments':
        return records.length;
      case 'doctors':
        return records
            .map((record) => (record['title'] as String? ?? '').trim())
            .where((name) => name.isNotEmpty)
            .map((name) => name.toLowerCase())
            .toSet()
            .length;
      case 'clinics':
        return records
            .map(
              (record) => (_metadata(record)['clinic'] as String? ?? '').trim(),
            )
            .where((name) => name.isNotEmpty)
            .map((name) => name.toLowerCase())
            .toSet()
            .length;
      case 'reminders':
        return records.where((record) {
          final metadata = _metadata(record);
          return metadata['reminder_enabled'] == true &&
              DateTime.tryParse(metadata['reminder_at'] as String? ?? '') !=
                  null;
        }).length;
      default:
        return 0;
    }
  }

  String _countLabel(BuildContext context, String category, int count) {
    final key = switch (category) {
      'appointments' => 'appointmentTileVisitsCount',
      'doctors' => 'appointmentTileDoctorCount',
      'clinics' => 'appointmentTileClinicCount',
      'reminders' => 'appointmentTileReminderCount',
      _ => 'appointmentTileVisitsCount',
    };
    return S.t(context, key).replaceFirst('{count}', '$count');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasAppointments = records.isNotEmpty;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardFeatureHeader(
              icon: Icons.event_available_rounded,
              title: S.t(context, 'appointmentManager'),
              subtitle: S.t(context, 'appointmentDashboardSubtitle'),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
              trailing: IconButton(
                tooltip: S.t(context, 'appointmentViewRecords'),
                onPressed: onOpenAppointments,
                style: IconButton.styleFrom(
                  foregroundColor: scheme.primary,
                  backgroundColor: scheme.primaryContainer.withValues(
                    alpha: .4,
                  ),
                  shape: RoundedRectangleBorder(
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: .14),
                    ),
                    borderRadius: BorderRadius.circular(19),
                  ),
                ),
                icon: const Icon(Icons.bar_chart_rounded),
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                const columns = 4;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _categories.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 112,
                  ),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final count = _countFor(category.key);
                    return Material(
                      color: Color.lerp(
                        scheme.surface,
                        category.color,
                        theme.brightness == Brightness.dark ? .16 : .10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: category.color.withValues(alpha: .18),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onOpenCategory(category.key),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(3, 9, 3, 8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                category.icon,
                                size: 29,
                                color: category.color,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                S.t(context, category.label),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurface,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  height: 1.12,
                                ),
                              ),
                              if (count > 0) ...[
                                const SizedBox(height: 3),
                                Text(
                                  _countLabel(context, category.key, count),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: category.color,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: .34),
                borderRadius: BorderRadius.circular(20),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final message = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasAppointments
                            ? S
                                  .t(
                                    context,
                                    records.length == 1
                                        ? 'appointmentOneSaved'
                                        : 'appointmentManySaved',
                                  )
                                  .replaceFirst('{count}', '${records.length}')
                            : S.t(context, 'appointmentNoRecords'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        S.t(
                          context,
                          hasAppointments
                              ? 'appointmentSavedHint'
                              : 'appointmentAddFirstHint',
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.25,
                        ),
                      ),
                    ],
                  );
                  final button = FilledButton.icon(
                    onPressed: onAddAppointment,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(S.t(context, 'appointmentAddAction')),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  );
                  if (constraints.maxWidth < 390) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: scheme.surface.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                hasAppointments
                                    ? Icons.event_note_rounded
                                    : Icons.calendar_today_outlined,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: message),
                          ],
                        ),
                        const SizedBox(height: 10),
                        button,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          hasAppointments
                              ? Icons.event_note_rounded
                              : Icons.calendar_today_outlined,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(child: message),
                      const SizedBox(width: 12),
                      button,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentRemindersView extends StatelessWidget {
  const _AppointmentRemindersView({
    required this.records,
    required this.onAdd,
    required this.onView,
    required this.onEdit,
  });

  final List<Map<String, Object?>> records;
  final VoidCallback onAdd;
  final ValueChanged<Map<String, Object?>> onView;
  final ValueChanged<Map<String, Object?>> onEdit;

  DateTime? _visitAt(Map<String, Object?> record) =>
      DateTime.tryParse(record['recorded_at'] as String? ?? '');

  DateTime? _reminderAt(Map<String, Object?> record) {
    final raw = _recordMetadata(record)['reminder_at'] as String?;
    return raw == null ? null : DateTime.tryParse(raw);
  }

  List<Map<String, Object?>> _sorted(
    Iterable<Map<String, Object?>> values, {
    required bool descending,
  }) {
    final result = values.toList();
    result.sort((a, b) {
      final aAt = _visitAt(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bAt = _visitAt(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return descending ? bAt.compareTo(aAt) : aAt.compareTo(bAt);
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final active = records.where((record) {
      final metadata = _recordMetadata(record);
      return metadata['reminder_enabled'] == true &&
          _reminderAt(record) != null;
    }).toList();
    final today = _sorted(
      active.where((record) {
        final visit = _visitAt(record);
        return visit != null &&
            DateUtils.isSameDay(visit, now) &&
            !visit.isBefore(now);
      }),
      descending: false,
    );
    final upcoming = _sorted(
      active.where((record) {
        final visit = _visitAt(record);
        return visit != null &&
            visit.isAfter(now) &&
            !DateUtils.isSameDay(visit, now);
      }),
      descending: false,
    );
    final pastDue = _sorted(
      active.where((record) {
        final visit = _visitAt(record);
        return visit == null || visit.isBefore(now);
      }),
      descending: true,
    );

    if (active.isEmpty) {
      return Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: Theme.of(context).colorScheme.primary,
                  size: 30,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                S.t(context, 'appointmentRemindersEmptyTitle'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                S.t(context, 'appointmentRemindersEmptyHint'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
                label: Text(S.t(context, 'appointmentAddAction')),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (upcoming.isNotEmpty)
          _AppointmentReminderGroup(
            title: S.t(context, 'appointmentRemindersUpcoming'),
            icon: Icons.upcoming_outlined,
            records: upcoming,
            onView: onView,
            onEdit: onEdit,
          ),
        if (today.isNotEmpty)
          _AppointmentReminderGroup(
            title: S.t(context, 'appointmentRemindersToday'),
            icon: Icons.today_outlined,
            records: today,
            onView: onView,
            onEdit: onEdit,
          ),
        if (pastDue.isNotEmpty)
          _AppointmentReminderGroup(
            title: S.t(context, 'appointmentRemindersPastDue'),
            icon: Icons.history_rounded,
            records: pastDue,
            onView: onView,
            onEdit: onEdit,
            pastDue: true,
          ),
      ],
    );
  }
}

class _AppointmentReminderGroup extends StatelessWidget {
  const _AppointmentReminderGroup({
    required this.title,
    required this.icon,
    required this.records,
    required this.onView,
    required this.onEdit,
    this.pastDue = false,
  });

  final String title;
  final IconData icon;
  final List<Map<String, Object?>> records;
  final ValueChanged<Map<String, Object?>> onView;
  final ValueChanged<Map<String, Object?>> onEdit;
  final bool pastDue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final accent = pastDue ? colorScheme.error : colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
            child: Row(
              children: [
                Icon(icon, size: 20, color: accent),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${records.length}',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: accent, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          for (final record in records)
            _AppointmentReminderCard(
              record: record,
              accent: accent,
              pastDue: pastDue,
              onView: () => onView(record),
              onEdit: () => onEdit(record),
            ),
        ],
      ),
    );
  }
}

class _AppointmentReminderCard extends StatelessWidget {
  const _AppointmentReminderCard({
    required this.record,
    required this.accent,
    required this.pastDue,
    required this.onView,
    required this.onEdit,
  });

  final Map<String, Object?> record;
  final Color accent;
  final bool pastDue;
  final VoidCallback onView;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final metadata = _recordMetadata(record);
    final visitAt = DateTime.tryParse(record['recorded_at'] as String? ?? '');
    final reminderAt = DateTime.tryParse(
      metadata['reminder_at'] as String? ?? '',
    );
    final dateFormat = localizedDateFormat(context, 'EEE, d MMM y · HH:mm');
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final clinic = (metadata['clinic'] as String? ?? '').trim();

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.cardStack),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.event_available_outlined, color: accent),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record['title'] as String? ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if ((metadata['specialty'] as String? ?? '')
                          .trim()
                          .isNotEmpty)
                        Text(
                          metadata['specialty'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    _appointmentReminderDueLabel(
                      context,
                      visitAt,
                      pastDue: pastDue,
                    ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            if (visitAt != null)
              _AppointmentReminderDetailLine(
                icon: Icons.calendar_month_outlined,
                label: S.t(context, 'appointmentVisitTime'),
                value: dateFormat.format(visitAt),
              ),
            if (reminderAt != null) ...[
              const SizedBox(height: 5),
              _AppointmentReminderDetailLine(
                icon: Icons.notifications_active_outlined,
                label: S.t(context, 'appointmentReminderTime'),
                value: dateFormat.format(reminderAt),
              ),
            ],
            if (clinic.isNotEmpty) ...[
              const SizedBox(height: 5),
              _AppointmentReminderDetailLine(
                icon: Icons.location_on_outlined,
                label: S.t(context, 'clinic'),
                value: clinic,
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: onView,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: Text(S.t(context, 'viewDetails')),
                  ),
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(S.t(context, 'edit')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentReminderDetailLine extends StatelessWidget {
  const _AppointmentReminderDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        icon,
        size: 17,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 7),
      Text(
        '$label: ',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      Expanded(
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

String _appointmentReminderDueLabel(
  BuildContext context,
  DateTime? visitAt, {
  required bool pastDue,
}) {
  if (pastDue) return S.t(context, 'appointmentRemindersPastDue');
  if (visitAt == null) return S.t(context, 'appointmentRemindersUpcoming');
  if (DateUtils.isSameDay(visitAt, DateTime.now())) {
    return S.t(context, 'appointmentRemindersToday');
  }
  final remaining = visitAt.difference(DateTime.now());
  if (remaining.inDays >= 1) {
    return S
        .t(context, 'appointmentDueInDays')
        .replaceFirst('{count}', '${remaining.inDays}');
  }
  if (remaining.inHours >= 1) {
    return S
        .t(context, 'appointmentDueInHours')
        .replaceFirst('{count}', '${remaining.inHours}');
  }
  return S
      .t(context, 'appointmentDueInMinutes')
      .replaceFirst('{count}', '${math.max(1, remaining.inMinutes)}');
}

class _CabinetSummaryMetric extends StatelessWidget {
  const _CabinetSummaryMetric({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: .82),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: scheme.primary, size: 25),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900, height: 1),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: scheme.onSurfaceVariant, height: 1.15),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CabinetExpirySummary extends StatelessWidget {
  const _CabinetExpirySummary({
    required this.title,
    required this.description,
    required this.date,
    required this.needsAttention,
  });

  final String title;
  final String description;
  final DateTime? date;
  final bool needsAttention;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: .82),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.calendar_month_rounded,
            color: scheme.primary,
            size: 25,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                maxLines: date == null ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (date != null) ...[
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: needsAttention
                        ? scheme.errorContainer
                        : scheme.surface.withValues(alpha: .86),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: FittedBox(
                    alignment: AlignmentDirectional.centerStart,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      localizedDateFormat(context, 'd MMM y').format(date!),
                      maxLines: 1,
                      softWrap: false,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: needsAttention ? scheme.error : scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class EmergencyHealthQuickAccess extends ConsumerWidget {
  const EmergencyHealthQuickAccess({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final revision = ref.watch(refreshProvider);
    final selectedMemberId = ref.watch(selectedMemberProvider);
    final db = ref.read(databaseProvider);
    return FutureBuilder<_EmergencyDashboardData>(
      key: ValueKey('emergency-medical-id-$selectedMemberId-$revision'),
      future: _loadEmergencyDashboardData(db, selectedMemberId),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final member = data?.member;
        final record = data?.records.isNotEmpty == true
            ? data!.records.first
            : null;
        final metadata = record == null
            ? const <String, Object?>{}
            : _recordMetadata(record);
        final bloodGroup = _emergencyValue(metadata, 'blood_group');
        final allergies = _emergencyValue(metadata, 'allergies');
        final conditions = _emergencyValue(metadata, 'conditions');
        final medicines = _emergencyValue(metadata, 'medicines');
        final contacts = _emergencyValue(metadata, 'contacts');
        final allergiesNoneKnown = metadata['allergies_none_known'] == true;
        final conditionsNoneKnown = metadata['conditions_none_known'] == true;
        final medicinesNoneKnown = metadata['medicines_none_known'] == true;
        final note = record?['note'] as String? ?? '';
        final updatedAt = DateTime.tryParse(
          record?['recorded_at'] as String? ?? '',
        )?.toLocal();
        final phone = _emergencyPhoneNumber(contacts);
        final shareText = _emergencyMedicalIdText(
          context,
          member,
          bloodGroup: bloodGroup,
          allergies: allergies,
          allergiesNoneKnown: allergiesNoneKnown,
          conditions: conditions,
          conditionsNoneKnown: conditionsNoneKnown,
          medicines: medicines,
          medicinesNoneKnown: medicinesNoneKnown,
          contacts: contacts,
          note: note,
          updatedAt: updatedAt,
        );
        final feature = healthFeature('emergency_card');
        final memberId = data?.memberId;

        Future<void> editHealthInformation() async {
          if (memberId == null) return;
          final saved = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => HealthRecordEditorPage(
                feature: feature,
                memberId: memberId,
                record: record,
              ),
            ),
          );
          if (saved == true && context.mounted) {
            ref.read(refreshProvider.notifier).refresh();
          }
        }

        Future<void> shareCard() async {
          try {
            await SharePlus.instance.share(
              ShareParams(
                text: shareText,
                subject: S.t(context, 'emergencyHealthCard'),
              ),
            );
          } catch (_) {
            if (context.mounted) {
              showMessage(context, S.t(context, 'shareCardFailed'));
            }
          }
        }

        Future<void> dialContact() async {
          if (phone == null) return;
          try {
            final opened = await launchUrl(
              Uri(scheme: 'tel', path: phone),
              mode: LaunchMode.externalApplication,
            );
            if (!opened && context.mounted) {
              showMessage(context, S.t(context, 'phoneActionUnavailable'));
            }
          } catch (_) {
            if (context.mounted) {
              showMessage(context, S.t(context, 'phoneActionUnavailable'));
            }
          }
        }

        Future<void> showEmergencyQr() async {
          try {
            final code = QrImage(
              QrCode.fromData(
                data: shareText,
                errorCorrectLevel: QrErrorCorrectLevel.L,
              ),
            );
            await showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: Text(S.t(dialogContext, 'emergencyQr')),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: CustomPaint(
                        size: const Size.square(230),
                        painter: _EmergencyQrPainter(code),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      S.t(dialogContext, 'qrPrivacyNote'),
                      textAlign: TextAlign.center,
                      style: Theme.of(dialogContext).textTheme.bodySmall,
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(S.t(dialogContext, 'cancel')),
                  ),
                ],
              ),
            );
          } catch (_) {
            if (context.mounted) {
              showMessage(context, S.t(context, 'qrCouldNotGenerate'));
            }
          }
        }

        return _EmergencyMedicalIdCard(
          loading: !snapshot.hasData && !snapshot.hasError,
          error: snapshot.hasError,
          bloodGroup: bloodGroup,
          allergies: allergies,
          allergiesNoneKnown: allergiesNoneKnown,
          conditions: conditions,
          conditionsNoneKnown: conditionsNoneKnown,
          medicines: medicines,
          medicinesNoneKnown: medicinesNoneKnown,
          contacts: contacts,
          phone: phone,
          onEdit: editHealthInformation,
          onShare: shareCard,
          onShowQr: showEmergencyQr,
          onCall: dialContact,
          onRetry: () => ref.read(refreshProvider.notifier).refresh(),
        );
      },
    );
  }
}

class EmergencyHealthCardPage extends StatelessWidget {
  const EmergencyHealthCardPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.t(context, 'emergencyHealthCard'))),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: const [EmergencyHealthQuickAccess()],
          ),
        ),
      ),
    ),
  );
}

class _EmergencyDashboardData {
  const _EmergencyDashboardData({
    required this.memberId,
    required this.member,
    required this.records,
  });

  final int memberId;
  final Map<String, Object?>? member;
  final List<Map<String, Object?>> records;
}

Future<_EmergencyDashboardData> _loadEmergencyDashboardData(
  AppDatabase db,
  int? requestedMemberId,
) async {
  final memberId = requestedMemberId ?? await db.ensureStarterProfile();
  final member = await db.familyMember(memberId);
  final records = await db.healthRecords(
    featureKey: 'emergency_card',
    memberId: memberId,
  );
  return _EmergencyDashboardData(
    memberId: memberId,
    member: member,
    records: records,
  );
}

String _emergencyValue(Map<String, Object?> metadata, String key) =>
    metadata[key]?.toString().trim() ?? '';

int? _emergencyAge(String? birthDate) {
  final birth = DateTime.tryParse(birthDate ?? '');
  if (birth == null || birth.isAfter(DateTime.now())) return null;
  final today = DateTime.now();
  var age = today.year - birth.year;
  if (today.month < birth.month ||
      (today.month == birth.month && today.day < birth.day)) {
    age--;
  }
  return age >= 0 ? age : null;
}

String? _emergencyPhoneNumber(String contact) {
  final match = RegExp(r'\+?\d[\d\s().-]{5,}\d').firstMatch(contact);
  if (match == null) return null;
  final phone = match.group(0)!.replaceAll(RegExp(r'[^\d+]'), '');
  final digits = phone.replaceAll('+', '');
  return digits.length >= 7 && digits.length <= 15 ? phone : null;
}

String _emergencyMedicalIdText(
  BuildContext context,
  Map<String, Object?>? member, {
  required String bloodGroup,
  required String allergies,
  required bool allergiesNoneKnown,
  required String conditions,
  required bool conditionsNoneKnown,
  required String medicines,
  required bool medicinesNoneKnown,
  required String contacts,
  required String note,
  required DateTime? updatedAt,
}) {
  final name = (member?['name'] as String? ?? '').trim();
  final age = _emergencyAge(member?['birth_date'] as String?);
  final relationship = (member?['relationship'] as String? ?? '').trim();
  return [
    S.t(context, 'personalMedicalId'),
    if (name.isNotEmpty) name,
    if (age != null) S.t(context, 'ageYears').replaceFirst('{age}', '$age'),
    if (relationship.isNotEmpty) relationship,
    '${S.t(context, 'bloodGroup')}: ${bloodGroup.isNotEmpty ? bloodGroup : S.t(context, 'notProvided')}',
    if (allergies.isNotEmpty)
      '${S.t(context, 'allergies')}: $allergies'
    else if (allergiesNoneKnown)
      S.t(context, 'noKnownAllergies'),
    if (allergies.isEmpty && !allergiesNoneKnown)
      '${S.t(context, 'allergies')}: ${S.t(context, 'notProvided')}',
    if (conditions.isNotEmpty)
      '${S.t(context, 'conditions')}: $conditions'
    else if (conditionsNoneKnown)
      S.t(context, 'noKnownConditions'),
    if (conditions.isEmpty && !conditionsNoneKnown)
      '${S.t(context, 'conditions')}: ${S.t(context, 'notProvided')}',
    if (medicines.isNotEmpty)
      '${S.t(context, 'currentMedicines')}: $medicines'
    else if (medicinesNoneKnown)
      S.t(context, 'noCurrentMedicines'),
    if (medicines.isEmpty && !medicinesNoneKnown)
      '${S.t(context, 'currentMedicines')}: ${S.t(context, 'notProvided')}',
    '${S.t(context, 'emergencyContact')}: ${contacts.isNotEmpty ? contacts : S.t(context, 'notProvided')}',
    if (note.trim().isNotEmpty)
      '${S.t(context, 'recordNotes')}: ${note.trim()}',
    if (updatedAt != null)
      '${S.t(context, 'updated')}: ${localizedDateFormat(context, 'd MMM y').format(updatedAt)}',
  ].join('\n');
}

class _EmergencyMedicalIdCard extends StatelessWidget {
  const _EmergencyMedicalIdCard({
    required this.loading,
    required this.error,
    required this.bloodGroup,
    required this.allergies,
    required this.allergiesNoneKnown,
    required this.conditions,
    required this.conditionsNoneKnown,
    required this.medicines,
    required this.medicinesNoneKnown,
    required this.contacts,
    required this.phone,
    required this.onEdit,
    required this.onShare,
    required this.onShowQr,
    required this.onCall,
    required this.onRetry,
  });

  final bool loading;
  final bool error;
  final String bloodGroup;
  final String allergies;
  final bool allergiesNoneKnown;
  final String conditions;
  final bool conditionsNoneKnown;
  final String medicines;
  final bool medicinesNoneKnown;
  final String contacts;
  final String? phone;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onShowQr;
  final VoidCallback onCall;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final answeredDetails = [
      bloodGroup.trim().isNotEmpty,
      allergies.trim().isNotEmpty || allergiesNoneKnown,
      conditions.trim().isNotEmpty || conditionsNoneKnown,
      medicines.trim().isNotEmpty || medicinesNoneKnown,
      contacts.trim().isNotEmpty,
    ];
    final completedDetails = answeredDetails
        .where((isAnswered) => isAnswered)
        .length;
    final cardComplete = !error && !loading && completedDetails == 5;
    final progress = completedDetails / answeredDetails.length;
    final details = [
      _EmergencyDetail(
        icon: Icons.water_drop_outlined,
        iconColor: scheme.error,
        title: S.t(context, 'bloodGroup'),
        value: bloodGroup.trim().isEmpty
            ? S.t(context, 'notProvided')
            : bloodGroup,
      ),
      _EmergencyDetail(
        icon: Icons.warning_amber_rounded,
        iconColor: scheme.tertiary,
        title: S.t(context, 'allergies'),
        value: allergies.trim().isNotEmpty
            ? allergies
            : allergiesNoneKnown
            ? S.t(context, 'noKnownAllergies')
            : S.t(context, 'notProvided'),
      ),
      _EmergencyDetail(
        icon: Icons.medical_information_outlined,
        iconColor: scheme.primary,
        title: S.t(context, 'conditions'),
        value: conditions.trim().isNotEmpty
            ? conditions
            : conditionsNoneKnown
            ? S.t(context, 'noKnownConditions')
            : S.t(context, 'notProvided'),
      ),
      _EmergencyDetail(
        icon: Icons.medication_outlined,
        iconColor: scheme.primary,
        title: S.t(context, 'currentMedicines'),
        value: medicines.trim().isNotEmpty
            ? medicines
            : medicinesNoneKnown
            ? S.t(context, 'noCurrentMedicines')
            : S.t(context, 'notProvided'),
      ),
      _EmergencyDetail(
        icon: Icons.call_outlined,
        iconColor: scheme.primary,
        title: S.t(context, 'emergencyContact'),
        value: contacts.trim().isEmpty ? S.t(context, 'notProvided') : contacts,
      ),
    ];
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.monitor_heart_rounded,
                    size: 29,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        S.t(context, 'emergencyHealthCard'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        S.t(context, 'personalMedicalId'),
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (error)
                  IconButton(
                    tooltip: S.t(context, 'retry'),
                    onPressed: onRetry,
                    icon: Icon(Icons.refresh_rounded, color: scheme.error),
                  )
                else
                  Tooltip(
                    message: S.t(
                      context,
                      cardComplete
                          ? 'emergencyCardComplete'
                          : 'emergencyCardNeedsDetails',
                    ),
                    child: Icon(
                      cardComplete
                          ? Icons.verified_user_rounded
                          : Icons.shield_outlined,
                      color: cardComplete
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      size: 28,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(color: scheme.outlineVariant.withValues(alpha: .7)),
            const SizedBox(height: 12),
            if (error)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  S.t(context, 'errorLoadingRecords'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.error),
                ),
              )
            else if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      S
                          .t(context, 'emergencyCardProgress')
                          .replaceFirst('{done}', '$completedDetails'),
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${(progress * 100).round()}%',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: scheme.primary.withValues(alpha: .14),
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 15),
              for (var index = 0; index < details.length; index++) ...[
                _EmergencyDetailRow(
                  detail: details[index],
                  onTap: onEdit,
                  phone: index == details.length - 1 ? phone : null,
                  onCall: onCall,
                ),
                if (index != details.length - 1)
                  Divider(
                    height: 1,
                    color: scheme.outlineVariant.withValues(alpha: .8),
                  ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onShowQr,
                      icon: const Icon(Icons.qr_code_2_rounded, size: 20),
                      label: Text(S.t(context, 'emergencyQr')),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: scheme.primary,
                        side: BorderSide(
                          color: scheme.primary.withValues(alpha: .7),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onShare,
                      icon: const Icon(Icons.share_rounded, size: 19),
                      label: Text(S.t(context, 'shareCard')),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: scheme.primary,
                        side: BorderSide(
                          color: scheme.primary.withValues(alpha: .7),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: Text(
                  S.t(
                    context,
                    cardComplete
                        ? 'editHealthInformation'
                        : 'completeEmergencyCard',
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: forest,
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                S.t(context, 'medicalSelfReported'),
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmergencyDetail {
  const _EmergencyDetail({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
}

class _EmergencyDetailRow extends StatelessWidget {
  const _EmergencyDetailRow({
    required this.detail,
    required this.onTap,
    required this.onCall,
    this.phone,
  });

  final _EmergencyDetail detail;
  final VoidCallback onTap;
  final String? phone;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            SizedBox(
              width: 42,
              child: Icon(detail.icon, color: detail.iconColor, size: 28),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    detail.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail.value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            if (phone != null)
              IconButton(
                tooltip: S.t(context, 'callEmergencyContact'),
                visualDensity: VisualDensity.compact,
                onPressed: onCall,
                icon: Icon(Icons.call_rounded, color: scheme.primary, size: 20),
              ),
            Icon(
              Icons.chevron_right_rounded,
              color: scheme.onSurfaceVariant,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmergencyQrPainter extends CustomPainter {
  const _EmergencyQrPainter(this.code);
  final QrImage code;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(Colors.white, BlendMode.src);
    final unit = size.width / (code.moduleCount + 8);
    final offset = unit * 4;
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var row = 0; row < code.moduleCount; row++) {
      for (var column = 0; column < code.moduleCount; column++) {
        if (!code.isDark(row, column)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            offset + column * unit,
            offset + row * unit,
            unit + .15,
            unit + .15,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EmergencyQrPainter oldDelegate) =>
      !identical(oldDelegate.code, code);
}

class _DashboardHealthData {
  const _DashboardHealthData({
    required this.enabledFeatures,
    required this.availableFeatures,
    required this.recordSummaries,
    required this.memberName,
    required this.memberId,
    required this.bmi,
    required this.heightCm,
    required this.weightKg,
    required this.bmiUpdatedAt,
    required this.vitalsRecords,
    required this.journalRecords,
    required this.emergencyRecords,
    required this.appointmentRecords,
    required this.familyCalendarRecords,
    required this.prescriptionRecords,
    required this.documentRecords,
    required this.stepRecords,
    required this.sleepRecords,
    required this.mealRecords,
    required this.vaccinationRecords,
    required this.expenseRecords,
    required this.stepGoal,
    required this.cabinetData,
    required this.waterMlToday,
    required this.totalHealthRecords,
    required this.order,
    required this.collapsed,
    required this.pinned,
  });

  final List<HealthFeature> enabledFeatures;
  final List<HealthFeature> availableFeatures;
  final Map<String, Map<String, Object?>> recordSummaries;
  final String memberName;
  final int memberId;
  final double? bmi;
  final double? heightCm;
  final double? weightKg;
  final String? bmiUpdatedAt;
  final List<Map<String, Object?>> vitalsRecords;
  final List<Map<String, Object?>> journalRecords;
  final List<Map<String, Object?>> emergencyRecords;
  final List<Map<String, Object?>> appointmentRecords;
  final List<Map<String, Object?>> familyCalendarRecords;
  final List<Map<String, Object?>> prescriptionRecords;
  final List<Map<String, Object?>> documentRecords;
  final List<Map<String, Object?>> stepRecords;
  final List<Map<String, Object?>> sleepRecords;
  final List<Map<String, Object?>> mealRecords;
  final List<Map<String, Object?>> vaccinationRecords;
  final List<Map<String, Object?>> expenseRecords;
  final int stepGoal;
  final _MedicineCabinetDashboardData cabinetData;
  final int waterMlToday;
  final int totalHealthRecords;
  final List<String> order;
  final Set<String> collapsed;
  final Set<String> pinned;
}

const _healthDashboardOrderSetting = 'health_dashboard_feature_order';
const _healthDashboardExpandedSetting = 'health_dashboard_expanded_features';
const _healthDashboardPinnedSetting = 'health_dashboard_pinned_features';

List<String> _decodePreferenceList(String? raw) {
  if (raw == null) return const [];
  try {
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded.whereType<String>().toList() : const [];
  } catch (_) {
    return const [];
  }
}

class EnabledHealthFeatureWidgets extends ConsumerStatefulWidget {
  const EnabledHealthFeatureWidgets({
    super.key,
    this.categoryFilter,
    this.showDashboardSections = true,
    this.onViewAll,
  });

  /// Category key used by the My Health hub (`wellness`, `health`, `records`,
  /// or `family`). Null and `all` show every enabled feature.
  final String? categoryFilter;
  final bool showDashboardSections;
  final VoidCallback? onViewAll;

  @override
  ConsumerState<EnabledHealthFeatureWidgets> createState() =>
      _EnabledHealthFeatureWidgetsState();
}

class _EnabledHealthFeatureWidgetsState
    extends ConsumerState<EnabledHealthFeatureWidgets> {
  static const _dashboardCategories = <(String, String, IconData)>[
    ('all', 'all', Icons.grid_view_rounded),
    ('wellness', 'wellnessTab', Icons.spa_rounded),
    ('health', 'healthTab', Icons.monitor_heart_rounded),
    ('records', 'recordsTab', Icons.folder_copy_rounded),
    ('family', 'familyTab', Icons.groups_rounded),
  ];

  late Future<_DashboardHealthData> _dashboard;
  List<String>? _orderOverride;
  Set<String>? _collapsedOverride;
  Set<String>? _pinnedOverride;
  String _dashboardCategory = 'all';
  bool _reordering = false;

  @override
  void initState() {
    super.initState();
    _dashboard = _loadDashboard();
  }

  Future<_DashboardHealthData> _loadDashboard() async {
    final db = ref.read(databaseProvider);
    final settings = await db.healthFeatureSettings();
    final appSettings = await db.settings();
    final enabled = healthFeatures
        .where(
          (feature) =>
              feature.key != 'weight_bmi' &&
              (feature.key != 'health_reports' ||
                  !widget.showDashboardSections) &&
              (feature.core || settings[feature.key] == true),
        )
        .toList();
    final available = healthFeatures
        .where(
          (feature) =>
              feature.key != 'weight_bmi' &&
              !feature.core &&
              settings[feature.key] != true,
        )
        .toList();
    final profiles = await db.familyMembers();
    var memberId = ref.read(selectedMemberProvider);
    memberId ??= profiles.isNotEmpty
        ? profiles.first['id'] as int
        : await db.ensureStarterProfile();
    final member = await db.familyMember(memberId);
    final recordSummaries = await db.healthFeatureDashboardSummary(memberId);
    final bmiRecord = await db.bmiMeasurement(memberId);
    final bmi = (bmiRecord?['bmi'] as num?)?.toDouble();
    final heightCm = (bmiRecord?['height_cm'] as num?)?.toDouble();
    final weightKg = (bmiRecord?['weight_kg'] as num?)?.toDouble();
    final stepRecords = await db.healthRecords(
      featureKey: 'step_counter',
      memberId: memberId,
    );
    final vitalsRecords = await db.healthRecords(
      featureKey: 'health_vitals',
      memberId: memberId,
    );
    final journalRecords = await db.healthRecords(
      featureKey: 'health_journal',
      memberId: memberId,
    );
    final emergencyRecords = await db.healthRecords(
      featureKey: 'emergency_card',
      memberId: memberId,
    );
    final appointmentRecords = await db.healthRecords(
      featureKey: 'appointments',
      memberId: memberId,
    );
    final familyCalendarRecords = await db.healthRecords(
      featureKey: 'family_calendar',
      memberId: memberId,
    );
    final prescriptionRecords = await db.healthRecords(
      featureKey: 'prescription_locker',
      memberId: memberId,
    );
    final documentRecords = await db.healthRecords(
      featureKey: 'document_vault',
      memberId: memberId,
    );
    final sleepRecords = await db.healthRecords(
      featureKey: 'sleep_tracker',
      memberId: memberId,
    );
    final mealRecords = await db.healthRecords(
      featureKey: 'meal_diary',
      memberId: memberId,
    );
    final vaccinationRecords = await db.healthRecords(
      featureKey: 'vaccinations',
      memberId: memberId,
    );
    final expenseRecords = await db.healthRecords(
      featureKey: 'medical_expenses',
      memberId: memberId,
    );
    final stepSetup = await db.healthFeatureSetup('step_counter');
    final stepGoal =
        (stepSetup['daily_goal_$memberId'] as num?)?.toInt() ??
        (stepSetup['daily_goal'] as num?)?.toInt() ??
        6000;
    final cabinetData = await _loadMedicineCabinetDashboardData(db, memberId);
    final today = DateUtils.dateOnly(DateTime.now());
    final waterLogs = await db.waterLogs(
      today,
      today.add(const Duration(days: 1)),
      memberId: memberId,
    );
    final savedOrder = _decodePreferenceList(
      appSettings[_healthDashboardOrderSetting],
    );
    final savedExpanded = _decodePreferenceList(
      appSettings[_healthDashboardExpandedSetting],
    );
    final savedPinned = _decodePreferenceList(
      appSettings[_healthDashboardPinnedSetting],
    ).toSet();
    final collapsed = appSettings[_healthDashboardExpandedSetting] == null
        ? enabled.skip(1).map((feature) => feature.key).toSet()
        : enabled
              .where((feature) => !savedExpanded.contains(feature.key))
              .map((feature) => feature.key)
              .toSet();
    return _DashboardHealthData(
      enabledFeatures: enabled,
      availableFeatures: available,
      recordSummaries: recordSummaries,
      memberName: member?['name'] as String? ?? 'Me',
      memberId: memberId,
      bmi: bmi != null && bmi.isFinite ? bmi : null,
      heightCm: heightCm != null && heightCm.isFinite && heightCm > 0
          ? heightCm
          : null,
      weightKg: weightKg != null && weightKg.isFinite && weightKg > 0
          ? weightKg
          : null,
      bmiUpdatedAt: bmiRecord?['updated_at'] as String?,
      vitalsRecords: vitalsRecords,
      journalRecords: journalRecords,
      emergencyRecords: emergencyRecords,
      appointmentRecords: appointmentRecords,
      familyCalendarRecords: familyCalendarRecords,
      prescriptionRecords: prescriptionRecords,
      documentRecords: documentRecords,
      stepRecords: stepRecords,
      sleepRecords: sleepRecords,
      mealRecords: mealRecords,
      vaccinationRecords: vaccinationRecords,
      expenseRecords: expenseRecords,
      stepGoal: stepGoal > 0 ? stepGoal : 6000,
      cabinetData: cabinetData,
      waterMlToday: waterLogs.fold<int>(
        0,
        (total, row) => total + ((row['amount_ml'] as num?)?.toInt() ?? 0),
      ),
      totalHealthRecords: recordSummaries.values.fold<int>(
        0,
        (total, summary) =>
            total + ((summary['record_count'] as num?)?.toInt() ?? 0),
      ),
      order: savedOrder,
      collapsed: collapsed,
      pinned: savedPinned,
    );
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _dashboard = _loadDashboard());
  }

  List<HealthFeature> _orderedFeatures(_DashboardHealthData data) {
    final pinned = _pinnedOverride ?? data.pinned;
    final order = _orderOverride ?? data.order;
    final rank = <String, int>{
      for (var index = 0; index < order.length; index++) order[index]: index,
    };
    final result = [...data.enabledFeatures];
    result.sort((a, b) {
      final pinOrder = (pinned.contains(b.key) ? 1 : 0).compareTo(
        pinned.contains(a.key) ? 1 : 0,
      );
      if (pinOrder != 0) return pinOrder;
      final aRank = rank[a.key] ?? order.length + healthFeatures.indexOf(a);
      final bRank = rank[b.key] ?? order.length + healthFeatures.indexOf(b);
      return aRank.compareTo(bRank);
    });
    return result;
  }

  bool _matchesHubCategory(HealthFeature feature) {
    final category = widget.categoryFilter;
    if (category == null || category == 'all') return true;
    return switch (category) {
      'wellness' => const {
        'health_journal',
        'step_counter',
        'sleep_tracker',
        'meal_diary',
      }.contains(feature.key),
      'health' => feature.key == 'health_vitals',
      'records' => const {
        'prescription_locker',
        'medicine_cabinet',
        'document_vault',
        'medical_expenses',
      }.contains(feature.key),
      'family' => const {
        'appointments',
        'family_calendar',
        'emergency_card',
        'vaccinations',
      }.contains(feature.key),
      _ => true,
    };
  }

  bool _matchesDashboardCategory(HealthFeature feature) {
    if (_dashboardCategory == 'all') return true;
    return switch (_dashboardCategory) {
      'wellness' => const {
        'health_journal',
        'step_counter',
        'sleep_tracker',
        'meal_diary',
      }.contains(feature.key),
      'health' => const {
        'health_vitals',
        'health_reports',
      }.contains(feature.key),
      'records' => const {
        'prescription_locker',
        'medicine_cabinet',
        'document_vault',
        'medical_expenses',
      }.contains(feature.key),
      'family' => const {
        'appointments',
        'family_calendar',
        'emergency_card',
        'vaccinations',
      }.contains(feature.key),
      _ => true,
    };
  }

  Widget _dashboardCategoryFilters(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.cardStack),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in _dashboardCategories) ...[
              ChoiceChip(
                avatar: Icon(item.$3, size: 17),
                label: Text(S.t(context, item.$2)),
                selected: _dashboardCategory == item.$1,
                onSelected: (_) {
                  if (_dashboardCategory == item.$1) return;
                  setState(() {
                    _dashboardCategory = item.$1;
                    _reordering = false;
                  });
                },
                selectedColor: scheme.primary,
                labelStyle: TextStyle(
                  color: _dashboardCategory == item.$1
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
    );
  }

  Set<String> _collapsedFeatures(_DashboardHealthData data) =>
      _collapsedOverride ?? data.collapsed;

  Set<String> _pinnedFeatures(_DashboardHealthData data) =>
      _pinnedOverride ?? data.pinned;

  Future<void> _saveOrder(List<HealthFeature> features) async {
    final keys = features.map((feature) => feature.key).toList();
    setState(() => _orderOverride = keys);
    try {
      await ref
          .read(databaseProvider)
          .saveSetting(_healthDashboardOrderSetting, jsonEncode(keys));
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'settingsSaveError'));
    }
  }

  Future<void> _toggleCollapsed(
    _DashboardHealthData data,
    String featureKey,
  ) async {
    final next = {..._collapsedFeatures(data)};
    if (!next.add(featureKey)) next.remove(featureKey);
    setState(() => _collapsedOverride = next);
    try {
      await ref
          .read(databaseProvider)
          .saveSetting(
            _healthDashboardExpandedSetting,
            jsonEncode(
              data.enabledFeatures
                  .where((feature) => !next.contains(feature.key))
                  .map((feature) => feature.key)
                  .toList(),
            ),
          );
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'settingsSaveError'));
    }
  }

  Future<void> _togglePinned(
    _DashboardHealthData data,
    String featureKey,
  ) async {
    final next = {..._pinnedFeatures(data)};
    if (!next.add(featureKey)) next.remove(featureKey);
    setState(() => _pinnedOverride = next);
    try {
      await ref
          .read(databaseProvider)
          .saveSetting(
            _healthDashboardPinnedSetting,
            jsonEncode(next.toList()),
          );
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'settingsSaveError'));
    }
  }

  Future<void> _reorder(
    _DashboardHealthData data,
    int oldIndex,
    int newIndex,
    List<HealthFeature> visibleFeatures,
  ) async {
    final visibleKeys = visibleFeatures.map((feature) => feature.key).toSet();
    final features = [...visibleFeatures];
    final feature = features.removeAt(oldIndex);
    features.insert(newIndex, feature);
    final hiddenFeatures = _orderedFeatures(data)
        .where((feature) => !visibleKeys.contains(feature.key));
    await _saveOrder([...features, ...hiddenFeatures]);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(refreshProvider, (_, _) => _reload());
    ref.listen(waterIntakeRefreshProvider, (_, _) => _reload());
    ref.listen(selectedMemberProvider, (_, _) => _reload());
    return FutureBuilder<_DashboardHealthData>(
      future: _dashboard,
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
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final data = snapshot.data!;
        final enabled = _orderedFeatures(data)
            .where(
              widget.showDashboardSections
                  ? _matchesDashboardCategory
                  : _matchesHubCategory,
            )
            .toList();
        final collapsed = _collapsedFeatures(data);
        final dashboardScrollable = Scrollable.maybeOf(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.showDashboardSections) ...[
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
                        S.t(context, 'yourHealthFeatures'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: S.t(
                        context,
                        _reordering ? 'doneReordering' : 'reorderFeatures',
                      ),
                      onPressed: enabled.isEmpty
                          ? null
                          : () => setState(() => _reordering = !_reordering),
                      icon: Icon(
                        _reordering
                            ? Icons.check_rounded
                            : Icons.swap_vert_rounded,
                      ),
                    ),
                    TextButton(
                      onPressed:
                          widget.onViewAll ?? () => _openFeatureList(context),
                      child: Text(S.t(context, 'viewAll')),
                    ),
                  ],
                ),
              ),
              _dashboardCategoryFilters(context),
            ],
            if (enabled.isEmpty && !widget.showDashboardSections)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.cardStack),
                child: EmptyPanel(
                  icon: Icons.health_and_safety_outlined,
                  title: S.t(context, 'myHealthEmptyTitle'),
                  subtitle: S.t(context, 'myHealthEmptyHint'),
                  action: S.t(context, 'exploreAllFeatures'),
                  onTap: widget.onViewAll ?? () => _openFeatureList(context),
                ),
              ),
            if (enabled.isEmpty && widget.showDashboardSections)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.cardStack),
                child: EmptyPanel(
                  icon: Icons.health_and_safety_outlined,
                  title: S.t(context, 'myHealthEmptyTitle'),
                  subtitle: S.t(context, 'myHealthEmptyHint'),
                  action: S.t(context, 'exploreAllFeatures'),
                  onTap: widget.onViewAll ?? () => _openFeatureList(context),
                ),
              ),
            if (enabled.isNotEmpty)
              ReorderableListView.builder(
                key: const ValueKey('dashboard-health-feature-order'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: enabled.length,
                onReorderItem: (oldIndex, newIndex) =>
                    _reorder(data, oldIndex, newIndex, enabled),
                itemBuilder: (context, index) {
                  final feature = enabled[index];
                  final summary = _dashboardFeatureSummary(
                    context,
                    data,
                    feature,
                  );
                  final summaryDetail = feature.key == 'medicine_cabinet'
                      ? _dashboardMedicineDetail(context, data)
                      : null;
                  final actionKey = feature.key == 'medicine_cabinet'
                      ? _dashboardMedicineActionKey(data)
                      : _dashboardFeatureActionKey(
                          feature,
                          data.recordSummaries[feature.key],
                          hasBmi: data.bmi != null,
                        );
                  final secondaryActionKey = null;
                  final isCollapsed = feature.key == 'medicine_cabinet'
                      ? false
                      : collapsed.contains(feature.key);
                  final featureCard = feature.key == 'medicine_cabinet'
                      ? _MedicineCabinetSummaryCard(
                          data: data.cabinetData,
                          dragIndex: index,
                          showDragHandle: _reordering,
                          onOpen: () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MedicinesPage(),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                        )
                      : feature.key == 'health_vitals'
                      ? _HealthVitalsSummaryCard(
                          records: data.vitalsRecords,
                          recordCount:
                              (data.recordSummaries['health_vitals']?['record_count']
                                      as num?)
                                  ?.toInt() ??
                              0,
                          dragIndex: index,
                          showDragHandle: _reordering,
                          onAddReading: () async {
                            await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialAdd: true,
                                ),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          onOpenHistory: () =>
                              _openEnabledFeature(context, ref, feature),
                        )
                      : feature.key == 'health_journal'
                      ? _HealthJournalSummaryCard(
                          records: data.journalRecords,
                          recordCount:
                              (data.recordSummaries['health_journal']?['record_count']
                                      as num?)
                                  ?.toInt() ??
                              0,
                          dragIndex: index,
                          showDragHandle: _reordering,
                          onAddNote: () async {
                            await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialAdd: true,
                                ),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          onOpenJournal: () =>
                              _openEnabledFeature(context, ref, feature),
                        )
                      : feature.key == 'prescription_locker'
                      ? _PrescriptionLockerSummaryCard(
                          prescriptionRecords: data.prescriptionRecords,
                          documentRecords: data.documentRecords,
                          recordCount:
                              data.prescriptionRecords.length +
                              data.documentRecords.length,
                          dragIndex: index,
                          showDragHandle: _reordering,
                          onAddPrescription: () async {
                            await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialAdd: true,
                                ),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          onOpenLocker: () =>
                              _openEnabledFeature(context, ref, feature),
                          onOpenCategory: (category) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialCategory: category,
                                ),
                              ),
                            );
                          },
                        )
                      : feature.key == 'document_vault'
                      ? _MedicalDocumentVaultSummaryCard(
                          records: data.documentRecords,
                          dragIndex: index,
                          showDragHandle: _reordering,
                          onAddDocument: () async {
                            await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialAdd: true,
                                ),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          onOpenVault: () =>
                              _openEnabledFeature(context, ref, feature),
                          onOpenCategory: (category) {
                            Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialCategory: category,
                                ),
                              ),
                            );
                          },
                        )
                      : feature.key == 'appointments'
                      ? _AppointmentManagerSummaryCard(
                          records: data.appointmentRecords,
                          dragIndex: index,
                          showDragHandle: _reordering,
                          onAddAppointment: () async {
                            await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialAdd: true,
                                ),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          onOpenAppointments: () =>
                              _openEnabledFeature(context, ref, feature),
                          onOpenCategory: (category) {
                            Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialCategory: category,
                                ),
                              ),
                            );
                          },
                        )
                      : feature.key == 'emergency_card'
                      ? _EmergencyHealthDashboardCard(
                          records: data.emergencyRecords,
                          dragIndex: index,
                          showDragHandle: _reordering,
                          onOpenCard: () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const EmergencyHealthCardPage(),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          onAddDetails: () async {
                            await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: feature,
                                  initialAdd: true,
                                ),
                              ),
                            );
                            if (mounted) {
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          onCall: (phone) async {
                            try {
                              final opened = await launchUrl(
                                Uri(scheme: 'tel', path: phone),
                                mode: LaunchMode.externalApplication,
                              );
                              if (!opened && context.mounted) {
                                showMessage(
                                  context,
                                  S.t(context, 'phoneActionUnavailable'),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                showMessage(
                                  context,
                                  S.t(context, 'phoneActionUnavailable'),
                                );
                              }
                            }
                          },
                        )
                      : _EnabledHealthFeatureCard(
                          feature: feature,
                          dragIndex: index,
                          dashboardScrollable: dashboardScrollable,
                          summary: summary,
                          summaryDetail: summaryDetail,
                          stepRecords: data.stepRecords,
                          sleepRecords: data.sleepRecords,
                          mealRecords: data.mealRecords,
                          vaccinationRecords: data.vaccinationRecords,
                          expenseRecords: data.expenseRecords,
                          familyCalendarRecords: data.familyCalendarRecords,
                          familyMemberName: data.memberName,
                          onAddEvent: () {
                            Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HealthFeatureRecordsPage(
                                  feature: healthFeature('family_calendar'),
                                  initialAdd: true,
                                ),
                              ),
                            ).then((_) {
                              if (context.mounted) {
                                ref.read(refreshProvider.notifier).refresh();
                              }
                            });
                          },
                          stepGoal: data.stepGoal,
                          stepMemberId: data.memberId,
                          stepHeightCm: data.heightCm,
                          stepWeightKg: data.weightKg,
                          actionKey: actionKey,
                          secondaryActionKey: secondaryActionKey,
                          recordCount:
                              (data.recordSummaries[feature
                                          .key]?['record_count']
                                      as num?)
                                  ?.toInt() ??
                              0,
                          collapsed: isCollapsed,
                          canCollapse:
                              feature.key != 'medicine_cabinet' &&
                              feature.key != 'step_counter' &&
                              feature.key != 'sleep_tracker' &&
                              feature.key != 'meal_diary' &&
                              feature.key != 'vaccinations' &&
                              feature.key != 'medical_expenses' &&
                              feature.key != 'family_calendar',
                          pinned: _pinnedFeatures(data).contains(feature.key),
                          showDragHandle: _reordering,
                          onToggleCollapsed: () =>
                              _toggleCollapsed(data, feature.key),
                          onTogglePinned: () =>
                              _togglePinned(data, feature.key),
                          onOpenFeature: () =>
                              _openEnabledFeature(context, ref, feature),
                          onAction: () => _openDashboardFeatureAction(
                            context,
                            ref,
                            feature,
                            data,
                            actionKey: actionKey,
                          ),
                          onSecondaryAction: secondaryActionKey == null
                              ? null
                              : () => _openDashboardFeatureAction(
                                  context,
                                  ref,
                                  feature,
                                  data,
                                  actionKey: secondaryActionKey,
                                ),
                        );
                  return Padding(
                    key: ValueKey(feature.key),
                    padding: const EdgeInsets.only(
                      bottom: AppSpacing.cardStack,
                    ),
                    child: featureCard,
                  );
                },
              ),
            if (widget.showDashboardSections)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 15,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        S
                            .t(context, 'healthFeaturesMoreAvailable')
                            .replaceFirst('{name}', data.memberName)
                            .replaceFirst(
                              '{count}',
                              '${data.availableFeatures.length}',
                            ),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (_reordering) ...[
                      const SizedBox(width: 8),
                      Text(
                        S.t(context, 'dragToReorder'),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (widget.showDashboardSections && data.availableFeatures.isEmpty)
              Padding(
                padding: const EdgeInsets.only(
                  bottom: AppSpacing.sectionBottom,
                ),
                child: Text(
                  S.t(context, 'noMoreHealthFeatures'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else if (widget.showDashboardSections)
              ...data.availableFeatures.map((feature) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.cardStack),
                  child: _DashboardAvailableFeatureCard(
                    feature: feature,
                    summary: _dashboardFeatureSummary(context, data, feature),
                    sleepRecords: data.sleepRecords,
                    mealRecords: data.mealRecords,
                    vaccinationRecords: data.vaccinationRecords,
                    expenseRecords: data.expenseRecords,
                    familyCalendarRecords: data.familyCalendarRecords,
                    familyMemberName: data.memberName,
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

String _dashboardFeatureSummary(
  BuildContext context,
  _DashboardHealthData data,
  HealthFeature feature,
) {
  final record = data.recordSummaries[feature.key];
  final count = (record?['record_count'] as num?)?.toInt() ?? 0;
  final latest = DateTime.tryParse(record?['latest_at'] as String? ?? '');
  final date = latest == null
      ? ''
      : localizedDateFormat(context, 'MMM d').format(latest);
  if (feature.key == 'weight_bmi' && data.bmi != null) {
    final updatedAt = DateTime.tryParse(data.bmiUpdatedAt ?? '');
    final updated = updatedAt == null
        ? ''
        : ' · ${S.t(context, 'updated')} ${localizedDateFormat(context, 'MMM d').format(updatedAt)}';
    return 'BMI ${data.bmi!.toStringAsFixed(1)}$updated';
  }
  if (feature.key == 'weight_bmi' && count == 0) {
    return S.t(context, 'dashboardBmiEmpty');
  }
  if (feature.key == 'medicine_cabinet') {
    final cabinet = data.cabinetData;
    if (cabinet.medicineCount == 0) {
      return S.t(context, 'dashboardNoMedicines');
    }
    if (cabinet.trackedMedicineCount == 0) {
      return S.t(context, 'dashboardStockTrackingOff');
    }
    if (cabinet.expiredMedicineCount > 0) {
      return S
          .t(
            context,
            cabinet.expiredMedicineCount == 1
                ? 'cabinetExpiredOne'
                : 'cabinetExpiredMany',
          )
          .replaceFirst('{count}', '${cabinet.expiredMedicineCount}');
    }
    if (cabinet.lowStockMedicineCount > 0) {
      return S
          .t(
            context,
            cabinet.lowStockMedicineCount == 1
                ? 'cabinetNeedsRefillOne'
                : 'cabinetNeedsRefillMany',
          )
          .replaceFirst('{count}', '${cabinet.lowStockMedicineCount}');
    }
    return S
        .t(
          context,
          cabinet.trackedMedicineCount == 1
              ? 'cabinetTrackedOne'
              : 'cabinetTrackedMany',
        )
        .replaceFirst('{count}', '${cabinet.trackedMedicineCount}');
  }
  if (feature.key == 'health_reports') {
    if (data.waterMlToday > 0) {
      return S
          .t(context, 'dashboardWaterToday')
          .replaceFirst('{amount}', '${data.waterMlToday}');
    }
    return data.totalHealthRecords == 0
        ? S.t(context, 'dashboardReportsEmpty')
        : S
              .t(context, 'dashboardHealthRecordCount')
              .replaceFirst('{count}', '${data.totalHealthRecords}');
  }
  if (feature.key == 'step_counter') {
    final today = DateUtils.dateOnly(DateTime.now());
    final steps = data.stepRecords.fold<int>(0, (total, row) {
      final at = DateTime.tryParse(row['recorded_at'] as String? ?? '');
      final value = (row['value'] as num?)?.toDouble();
      if (at == null || value == null || !value.isFinite || value < 0) {
        return total;
      }
      return DateUtils.isSameDay(at.toLocal(), today)
          ? total + value.round()
          : total;
    });
    return S
        .t(context, 'dashboardStepsToday')
        .replaceFirst('{count}', '$steps');
  }
  if (count == 0) return S.t(context, 'dashboardFeatureEmpty');
  final dateLabel = date.isEmpty
      ? ''
      : S.t(context, 'dashboardUpdatedDate').replaceFirst('{date}', date);
  return S
      .t(context, 'dashboardRecordCount')
      .replaceFirst('{count}', '$count')
      .replaceFirst(
        '{record_label}',
        S.t(
          context,
          count == 1 ? 'dashboardRecordSingular' : 'dashboardRecordPlural',
        ),
      )
      .replaceFirst('{date}', dateLabel);
}

String _dashboardMedicineDetail(
  BuildContext context,
  _DashboardHealthData data,
) {
  final cabinet = data.cabinetData;
  if (cabinet.medicineCount == 0) {
    return S.t(context, 'dashboardNoMedicinesDetail');
  }
  if (cabinet.trackedMedicineCount == 0) {
    return S
        .t(
          context,
          cabinet.medicineCount == 1
              ? 'dashboardTrackingOffDetailOne'
              : 'dashboardTrackingOffDetailMany',
        )
        .replaceFirst('{count}', '${cabinet.medicineCount}');
  }
  final alerts = <String>[];
  if (cabinet.expiredMedicineCount > 0) {
    alerts.add(
      S
          .t(context, 'dashboardExpiredCount')
          .replaceFirst('{count}', '${cabinet.expiredMedicineCount}'),
    );
  }
  if (cabinet.lowStockMedicineCount > 0) {
    alerts.add(
      S
          .t(context, 'dashboardLowStockCount')
          .replaceFirst('{count}', '${cabinet.lowStockMedicineCount}'),
    );
  }
  if (alerts.isNotEmpty) return alerts.join(' · ');
  if (cabinet.nextExpiryMedicine != null && cabinet.nextExpiryDate != null) {
    return S
        .t(context, 'dashboardNextExpiry')
        .replaceFirst('{name}', cabinet.nextExpiryMedicine!)
        .replaceFirst(
          '{date}',
          localizedDateFormat(context, 'MMM d').format(cabinet.nextExpiryDate!),
        );
  }
  return S.t(context, 'dashboardAllStockGood');
}

String _dashboardMedicineActionKey(_DashboardHealthData data) {
  final cabinet = data.cabinetData;
  if (cabinet.medicineCount == 0) return 'dashboardAddCabinetMedicine';
  if (cabinet.trackedMedicineCount == 0) return 'dashboardSetupStockTracking';
  if (cabinet.lowStockMedicineCount > 0) return 'dashboardRecordRefill';
  final today = DateUtils.dateOnly(DateTime.now());
  final nextExpiry = cabinet.nextExpiryDate;
  if (cabinet.expiredMedicineCount > 0 ||
      (nextExpiry != null && nextExpiry.difference(today).inDays <= 30)) {
    return 'dashboardReviewExpiry';
  }
  return 'dashboardManageCabinet';
}

enum _DashboardStepPeriod { day, week, month }

class _DashboardStepPoint {
  const _DashboardStepPoint({
    required this.label,
    required this.detailLabel,
    required this.steps,
    required this.hasRecord,
  });

  final String label;
  final String detailLabel;
  final int steps;
  final bool hasRecord;
}

class _DashboardStepCounter extends ConsumerStatefulWidget {
  const _DashboardStepCounter({
    required this.records,
    required this.dailyGoal,
    required this.memberId,
    required this.heightCm,
    required this.weightKg,
    required this.onLogSteps,
  });

  final List<Map<String, Object?>> records;
  final int dailyGoal;
  final int memberId;
  final double? heightCm;
  final double? weightKg;
  final VoidCallback onLogSteps;

  @override
  ConsumerState<_DashboardStepCounter> createState() =>
      _DashboardStepCounterState();
}

class _DashboardStepCounterState extends ConsumerState<_DashboardStepCounter> {
  _DashboardStepPeriod _period = _DashboardStepPeriod.week;
  late int _dailyGoal = widget.dailyGoal;

  @override
  void didUpdateWidget(covariant _DashboardStepCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dailyGoal != widget.dailyGoal ||
        oldWidget.memberId != widget.memberId) {
      _dailyGoal = widget.dailyGoal;
    }
  }

  Map<DateTime, int> get _dailySteps {
    final totals = <DateTime, int>{};
    for (final record in widget.records) {
      final recordedAt = DateTime.tryParse(
        record['recorded_at'] as String? ?? '',
      );
      final value = (record['value'] as num?)?.toDouble();
      if (recordedAt == null || value == null || !value.isFinite || value < 0) {
        continue;
      }
      final day = DateUtils.dateOnly(recordedAt.toLocal());
      totals.update(
        day,
        (count) => count + value.round(),
        ifAbsent: () => value.round(),
      );
    }
    return totals;
  }

  int _valueFor(Map<DateTime, int> totals, DateTime day) =>
      totals[DateUtils.dateOnly(day)] ?? 0;

  List<_DashboardStepPoint> _points(BuildContext context) {
    final totals = _dailySteps;
    final now = DateUtils.dateOnly(DateTime.now());
    switch (_period) {
      case _DashboardStepPeriod.day:
        return [
          _DashboardStepPoint(
            label: S.t(context, 'today'),
            detailLabel: DateFormat(
              'EEE, MMM d',
              Localizations.localeOf(context).toString(),
            ).format(now),
            steps: _valueFor(totals, now),
            hasRecord: totals.containsKey(now),
          ),
        ];
      case _DashboardStepPeriod.week:
        return List.generate(7, (index) {
          final day = now.subtract(Duration(days: 6 - index));
          return _DashboardStepPoint(
            label: DateFormat(
              'EEE',
              Localizations.localeOf(context).toString(),
            ).format(day),
            detailLabel: DateFormat(
              'EEE, MMM d',
              Localizations.localeOf(context).toString(),
            ).format(day),
            steps: _valueFor(totals, day),
            hasRecord: totals.containsKey(DateUtils.dateOnly(day)),
          );
        });
      case _DashboardStepPeriod.month:
        final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
        final weeks = (daysInMonth / 7).ceil();
        return List.generate(weeks, (index) {
          final start = index * 7 + 1;
          final end = math.min(start + 6, daysInMonth);
          var steps = 0;
          var hasRecord = false;
          for (var day = start; day <= end; day++) {
            final date = DateTime(now.year, now.month, day);
            steps += _valueFor(totals, date);
            hasRecord |= totals.containsKey(DateUtils.dateOnly(date));
          }
          final firstDate = DateTime(now.year, now.month, start);
          final lastDate = DateTime(now.year, now.month, end);
          final dateFormat = DateFormat(
            'MMM d',
            Localizations.localeOf(context).toString(),
          );
          return _DashboardStepPoint(
            label: '$start–$end',
            detailLabel:
                '${dateFormat.format(firstDate)}–${dateFormat.format(lastDate)}',
            steps: steps,
            hasRecord: hasRecord,
          );
        });
    }
  }

  Future<void> _editDailyGoal() async {
    final controller = TextEditingController(text: '$_dailyGoal');
    final formKey = GlobalKey<FormState>();
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.t(dialogContext, 'dailyStepGoal')),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            decoration: InputDecoration(
              hintText: S.t(dialogContext, 'dailyStepGoalHint'),
              suffixText: S.t(dialogContext, 'stepCount').toLowerCase(),
            ),
            validator: (text) {
              final parsed = int.tryParse(text?.trim() ?? '');
              return parsed == null || parsed <= 0 || parsed >= 1000000
                  ? S.t(dialogContext, 'stepGoalInvalid')
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(S.t(dialogContext, 'cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null) Navigator.pop(dialogContext, parsed);
            },
            child: Text(S.t(dialogContext, 'save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;

    try {
      final db = ref.read(databaseProvider);
      final setup = await db.healthFeatureSetup('step_counter');
      await db.setHealthFeatureEnabled(
        'step_counter',
        true,
        setup: {...setup, 'daily_goal_${widget.memberId}': value},
      );
      if (!mounted) return;
      setState(() => _dailyGoal = value);
      showMessage(context, S.t(context, 'stepGoalUpdated'));
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'settingsSaveError'));
    }
  }

  Future<void> _showPointDetails(
    _DashboardStepPoint point,
  ) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final formatter = NumberFormat.decimalPattern(
        Localizations.localeOf(sheetContext).toString(),
      );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                point.detailLabel,
                style: Theme.of(sheetContext).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.directions_walk_rounded,
                    color: Theme.of(sheetContext).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${formatter.format(point.steps)} ${S.t(sheetContext, 'stepCount').toLowerCase()}',
                    style: Theme.of(sheetContext).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              if (!point.hasRecord) ...[
                const SizedBox(height: 10),
                Text(
                  S.t(sheetContext, 'stepRecordMissing'),
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );

  ({int total, int average, int daysTracked}) _selectedPeriodStats(
    Map<DateTime, int> totals,
  ) {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = switch (_period) {
      _DashboardStepPeriod.day => today,
      _DashboardStepPeriod.week => today.subtract(const Duration(days: 6)),
      _DashboardStepPeriod.month => DateTime(today.year, today.month),
    };
    final dates = totals.keys
        .where((date) => !date.isBefore(start) && !date.isAfter(today))
        .toList();
    final total = dates.fold<int>(0, (sum, date) => sum + totals[date]!);
    return (
      total: total,
      average: dates.isEmpty ? 0 : (total / dates.length).round(),
      daysTracked: dates.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totals = _dailySteps;
    final today = DateUtils.dateOnly(DateTime.now());
    final todaySteps = _valueFor(totals, today);
    final progress = _dailyGoal <= 0
        ? 0.0
        : (todaySteps / _dailyGoal).clamp(0.0, 1.0);
    final strideCm = widget.heightCm == null ? 75.0 : widget.heightCm! * .415;
    final distanceKm = todaySteps * strideCm / 100000;
    final caloriesPerStep = widget.weightKg == null
        ? .04
        : widget.weightKg! * .0005;
    final calories = todaySteps * caloriesPerStep;
    final points = _points(context);
    final weekPoints = List.generate(7, (index) {
      final day = today.subtract(Duration(days: 6 - index));
      return _DashboardStepPoint(
        label: DateFormat(
          'EEE',
          Localizations.localeOf(context).toString(),
        ).format(day),
        detailLabel: DateFormat(
          'EEE, MMM d',
          Localizations.localeOf(context).toString(),
        ).format(day),
        steps: _valueFor(totals, day),
        hasRecord: totals.containsKey(day),
      );
    });
    final weekStart = today.subtract(const Duration(days: 6));
    final monthStart = DateTime(today.year, today.month);
    int totalFrom(DateTime start) => totals.entries
        .where(
          (entry) => !entry.key.isBefore(start) && !entry.key.isAfter(today),
        )
        .fold<int>(0, (total, entry) => total + entry.value);
    final weekTotal = totalFrom(weekStart);
    final monthTotal = totalFrom(monthStart);
    final locale = Localizations.localeOf(context).toString();
    final numberFormat = NumberFormat.decimalPattern(locale);
    final periodStats = _selectedPeriodStats(totals);
    final hasPeriodData = periodStats.daysTracked > 0;
    final periodSummary = !hasPeriodData
        ? null
        : switch (_period) {
            _DashboardStepPeriod.day => S.t(context, 'stepDayChartHint'),
            _ =>
              S
                  .t(context, 'stepPeriodSummary')
                  .replaceFirst(
                    '{total}',
                    numberFormat.format(periodStats.total),
                  )
                  .replaceFirst(
                    '{average}',
                    numberFormat.format(periodStats.average),
                  ),
          };
    final periodDetail = _period == _DashboardStepPeriod.day || !hasPeriodData
        ? null
        : S
              .t(context, 'stepAverageRecordedDays')
              .replaceFirst('{count}', '${periodStats.daysTracked}');

    final theme = Theme.of(context);
    final motionDisabled = MediaQuery.disableAnimationsOf(context);
    final recordTitle = widget.records.isEmpty
        ? S.t(context, 'stepNoRecordsYet')
        : S
              .t(context, 'dashboardStepsToday')
              .replaceFirst('{count}', numberFormat.format(todaySteps));
    final recordSubtitle = widget.records.isEmpty
        ? S.t(context, 'stepStartLogging')
        : S
              .t(context, 'stepGoalSummary')
              .replaceFirst('{count}', numberFormat.format(_dailyGoal));

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final ringSize = constraints.maxWidth < 370 ? 126.0 : 142.0;
              return Row(
                children: [
                  SizedBox.square(
                    dimension: ringSize,
                    child: Semantics(
                      button: true,
                      label: S.t(context, 'editDailyGoal'),
                      child: Tooltip(
                        message: S.t(context, 'editDailyGoal'),
                        child: InkWell(
                          onTap: _editDailyGoal,
                          customBorder: const CircleBorder(),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: progress),
                                duration: motionDisabled
                                    ? Duration.zero
                                    : const Duration(milliseconds: 650),
                                curve: Curves.easeOutCubic,
                                builder: (context, animatedProgress, _) =>
                                    SizedBox.expand(
                                      child: CircularProgressIndicator(
                                        value: animatedProgress,
                                        strokeWidth: 9,
                                        strokeCap: StrokeCap.round,
                                        backgroundColor: scheme.primaryContainer
                                            .withValues(alpha: .55),
                                        color: scheme.primary,
                                        semanticsLabel: S.t(
                                          context,
                                          'stepCount',
                                        ),
                                      ),
                                    ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.directions_walk_rounded,
                                    color: scheme.primary,
                                    size: 22,
                                  ),
                                  const SizedBox(height: 2),
                                  AnimatedSwitcher(
                                    duration: motionDisabled
                                        ? Duration.zero
                                        : const Duration(milliseconds: 240),
                                    child: Text(
                                      numberFormat.format(todaySteps),
                                      key: ValueKey(todaySteps),
                                      maxLines: 1,
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                          ),
                                    ),
                                  ),
                                  Text(
                                    '/ ${numberFormat.format(_dailyGoal)} ${S.t(context, 'stepCount').toLowerCase()}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        _DashboardStepPeriodTile(
                          icon: Icons.calendar_month_outlined,
                          color: scheme.secondary,
                          title: S.t(context, 'stepThisWeek'),
                          value: numberFormat.format(weekTotal),
                        ),
                        const SizedBox(height: 8),
                        _DashboardStepPeriodTile(
                          icon: Icons.calendar_month_rounded,
                          color: const Color(0xFFE19A37),
                          title: S.t(context, 'stepThisMonth'),
                          value: numberFormat.format(monthTotal),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
            decoration: BoxDecoration(
              color: Color.lerp(
                scheme.surface,
                scheme.secondary,
                theme.brightness == Brightness.dark ? .11 : .045,
              ),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Row(
              children: [
                for (final point in weekPoints)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label:
                          '${point.detailLabel}: ${numberFormat.format(point.steps)} ${S.t(context, 'stepCount').toLowerCase()}',
                      child: InkWell(
                        onTap: () => _showPointDetails(point),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Column(
                            children: [
                              Text(
                                point.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color:
                                      point.detailLabel ==
                                          weekPoints.last.detailLabel
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                  fontWeight:
                                      point.detailLabel ==
                                          weekPoints.last.detailLabel
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 5),
                              SizedBox.square(
                                dimension: 22,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    TweenAnimationBuilder<double>(
                                      tween: Tween(
                                        begin: 0,
                                        end: point.hasRecord
                                            ? (point.steps / _dailyGoal).clamp(
                                                0.0,
                                                1.0,
                                              )
                                            : 0.0,
                                      ),
                                      duration: motionDisabled
                                          ? Duration.zero
                                          : const Duration(milliseconds: 420),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, value, _) =>
                                          CircularProgressIndicator(
                                            value: value,
                                            strokeWidth: 2.5,
                                            color: scheme.primary,
                                            backgroundColor: point.hasRecord
                                                ? scheme.primaryContainer
                                                : scheme.outlineVariant,
                                          ),
                                    ),
                                    if (point.hasRecord && point.steps == 0)
                                      Icon(
                                        Icons.check_rounded,
                                        size: 12,
                                        color: scheme.primary,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _DashboardStepMetric(
                  icon: Icons.local_fire_department_rounded,
                  label:
                      '${S.t(context, 'calories')} · ${S.t(context, 'estimatedShort')}',
                  value: numberFormat.format(calories.round()),
                  unit: 'kcal',
                  color: const Color(0xFFE69A4B),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _DashboardStepMetric(
                  icon: Icons.straighten_rounded,
                  label:
                      '${S.t(context, 'distance')} · ${S.t(context, 'estimatedShort')}',
                  value: distanceKm.toStringAsFixed(1),
                  unit: 'km',
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  S.t(context, 'stepActivity'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SegmentedButton<_DashboardStepPeriod>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  textStyle: WidgetStatePropertyAll(theme.textTheme.labelSmall),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
                segments: [
                  ButtonSegment(
                    value: _DashboardStepPeriod.day,
                    label: Text(S.t(context, 'day')),
                  ),
                  ButtonSegment(
                    value: _DashboardStepPeriod.week,
                    label: Text(S.t(context, 'week')),
                  ),
                  ButtonSegment(
                    value: _DashboardStepPeriod.month,
                    label: Text(S.t(context, 'month')),
                  ),
                ],
                selected: {_period},
                onSelectionChanged: (selection) =>
                    setState(() => _period = selection.first),
              ),
            ],
          ),
          if (periodSummary != null) ...[
            const SizedBox(height: 7),
            Text(
              periodSummary,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ],
          if (periodDetail != null) ...[
            const SizedBox(height: 2),
            Text(
              periodDetail,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 7),
          SizedBox(
            height: 88,
            child: hasPeriodData
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final point in points)
                        Expanded(
                          child: _period == _DashboardStepPeriod.day
                              ? Center(
                                  child: SizedBox(
                                    width: 56,
                                    child: _DashboardStepBar(
                                      point: point,
                                      maxSteps: _dailyGoal,
                                      color: scheme.primary,
                                      track: scheme.surfaceContainerHighest,
                                      onTap: () => _showPointDetails(point),
                                    ),
                                  ),
                                )
                              : _DashboardStepBar(
                                  point: point,
                                  maxSteps: points.fold<int>(
                                    _dailyGoal,
                                    (max, p) => math.max(max, p.steps),
                                  ),
                                  color: scheme.primary,
                                  track: scheme.surfaceContainerHighest,
                                  onTap: () => _showPointDetails(point),
                                ),
                        ),
                    ],
                  )
                : Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.directions_walk_outlined,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            S.t(context, 'stepNoDataHint'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            S.t(context, 'stepEstimatesDisclaimer'),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Color.lerp(
                scheme.surface,
                scheme.primary,
                theme.brightness == Brightness.dark ? .12 : .055,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final summary = Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.directions_walk_rounded,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            recordTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            recordSubtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                final button = FilledButton.icon(
                  onPressed: widget.onLogSteps,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(S.t(context, 'dashboardLogSteps')),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                );
                if (constraints.maxWidth < 390) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [summary, const SizedBox(height: 9), button],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: summary),
                    const SizedBox(width: 10),
                    button,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardStepPeriodTile extends StatelessWidget {
  const _DashboardStepPeriodTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Color.lerp(
          scheme.surface,
          color,
          theme.brightness == Brightness.dark ? .19 : .09,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 23),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  '$value ${S.t(context, 'stepCount').toLowerCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardStepMetric extends StatelessWidget {
  const _DashboardStepMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      unit,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardStepBar extends StatelessWidget {
  const _DashboardStepBar({
    required this.point,
    required this.maxSteps,
    required this.color,
    required this.track,
    required this.onTap,
  });

  final _DashboardStepPoint point;
  final int maxSteps;
  final Color color;
  final Color track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fraction = maxSteps <= 0
        ? 0.0
        : (point.steps / maxSteps).clamp(0.0, 1.0);
    final textColor = Theme.of(context).colorScheme.onSurfaceVariant;
    final detail = point.hasRecord
        ? '${point.detailLabel}: ${NumberFormat.decimalPattern().format(point.steps)} ${S.t(context, 'stepCount').toLowerCase()}'
        : '${point.detailLabel}: ${S.t(context, 'stepRecordMissing')}';
    return Semantics(
      button: true,
      label: detail,
      child: Tooltip(
        message: detail,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                children: [
                  SizedBox(
                    height: 15,
                    child: FittedBox(
                      child: Text(
                        point.hasRecord
                            ? NumberFormat.compact().format(point.steps)
                            : '–',
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final height = constraints.maxHeight * fraction;
                        return Align(
                          alignment: Alignment.bottomCenter,
                          child: AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            width: double.infinity,
                            height: !point.hasRecord
                                ? 2
                                : point.steps == 0
                                ? 4
                                : height,
                            decoration: BoxDecoration(
                              color: point.hasRecord ? color : track,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    point.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(fontSize: 9, color: textColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardAvailableFeatureCard extends ConsumerStatefulWidget {
  const _DashboardAvailableFeatureCard({
    required this.feature,
    required this.summary,
    required this.sleepRecords,
    required this.mealRecords,
    required this.vaccinationRecords,
    required this.expenseRecords,
    required this.familyCalendarRecords,
    required this.familyMemberName,
  });

  final HealthFeature feature;
  final String summary;
  final List<Map<String, Object?>> sleepRecords;
  final List<Map<String, Object?>> mealRecords;
  final List<Map<String, Object?>> vaccinationRecords;
  final List<Map<String, Object?>> expenseRecords;
  final List<Map<String, Object?>> familyCalendarRecords;
  final String familyMemberName;

  @override
  ConsumerState<_DashboardAvailableFeatureCard> createState() =>
      _DashboardAvailableFeatureCardState();
}

class _DashboardAvailableFeatureCardState
    extends ConsumerState<_DashboardAvailableFeatureCard> {
  bool _busy = false;

  Future<void> _enable() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(databaseProvider)
          .setHealthFeatureEnabled(widget.feature.key, true);
      if (const {
        'appointments',
        'family_calendar',
        'vaccinations',
      }.contains(widget.feature.key)) {
        await ref.read(notificationServiceProvider).rebuildSchedules();
      }
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) showMessage(context, S.t(context, 'featureEnabledMessage'));
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'errorLoadingRecords'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.feature.key == 'sleep_tracker') {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardFeatureHeader(
                icon: widget.feature.icon,
                title: S.t(context, widget.feature.nameKey),
                subtitle: S.t(context, widget.feature.descriptionKey),
                trailing: _DashboardFeatureStatusBadge(
                  label: S.t(context, 'featureAvailable'),
                ),
              ),
              const SizedBox(height: 12),
              _SleepTrackerDashboardSummary(
                records: widget.sleepRecords,
                footerAction: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 7,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _enable,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(S.t(context, 'enableShort')),
                    ),
                    FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => _openFeatureDetail(context, widget.feature),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        backgroundColor: scheme.surfaceContainerHighest,
                        foregroundColor: scheme.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(S.t(context, 'openShort')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (widget.feature.key == 'meal_diary') {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardFeatureHeader(
                icon: widget.feature.icon,
                title: S.t(context, widget.feature.nameKey),
                subtitle: S.t(context, widget.feature.descriptionKey),
                trailing: _DashboardFeatureStatusBadge(
                  label: S.t(context, 'featureAvailable'),
                ),
              ),
              const SizedBox(height: 12),
              _MealDiaryDashboardSummary(
                records: widget.mealRecords,
                footerAction: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 7,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _enable,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(S.t(context, 'enableShort')),
                    ),
                    FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => _openFeatureDetail(context, widget.feature),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        backgroundColor: scheme.surfaceContainerHighest,
                        foregroundColor: scheme.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(S.t(context, 'openShort')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (widget.feature.key == 'vaccinations') {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardFeatureHeader(
                icon: widget.feature.icon,
                title: S.t(context, widget.feature.nameKey),
                subtitle: S.t(context, widget.feature.descriptionKey),
                trailing: _DashboardFeatureStatusBadge(
                  label: S.t(context, 'featureAvailable'),
                ),
              ),
              const SizedBox(height: 12),
              _VaccinationDashboardSummary(
                records: widget.vaccinationRecords,
                footerAction: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 7,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _enable,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(S.t(context, 'enableShort')),
                    ),
                    FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => _openFeatureDetail(context, widget.feature),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        backgroundColor: scheme.surfaceContainerHighest,
                        foregroundColor: scheme.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(S.t(context, 'openShort')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (widget.feature.key == 'family_calendar') {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardFeatureHeader(
                icon: widget.feature.icon,
                title: S.t(context, widget.feature.nameKey),
                subtitle: S.t(context, 'familyCalendarDashboardSubtitle'),
                trailing: _DashboardFeatureStatusBadge(
                  label: S.t(context, 'featureAvailable'),
                ),
              ),
              const SizedBox(height: 12),
              _FamilyCalendarDashboardSummary(
                records: widget.familyCalendarRecords,
                memberName: widget.familyMemberName,
                onOpenCalendar: () =>
                    _openFeatureDetail(context, widget.feature),
                footerAction: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 7,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _enable,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(S.t(context, 'enableShort')),
                    ),
                    FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => _openFeatureDetail(context, widget.feature),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        backgroundColor: scheme.surfaceContainerHighest,
                        foregroundColor: scheme.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(S.t(context, 'openShort')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (widget.feature.key == 'medical_expenses') {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardFeatureHeader(
                icon: widget.feature.icon,
                title: S.t(context, widget.feature.nameKey),
                subtitle: S.t(context, 'medicalExpensesDashboardSubtitle'),
                trailing: _DashboardFeatureStatusBadge(
                  label: S.t(context, 'featureAvailable'),
                ),
              ),
              const SizedBox(height: 12),
              _MedicalExpenseDashboardSummary(
                records: widget.expenseRecords,
                footerAction: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 7,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _enable,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(S.t(context, 'enableShort')),
                    ),
                    FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => _openFeatureDetail(context, widget.feature),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        backgroundColor: scheme.surfaceContainerHighest,
                        foregroundColor: scheme.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(S.t(context, 'openShort')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DashboardFeatureHeader(
              icon: widget.feature.icon,
              title: S.t(context, widget.feature.nameKey),
              subtitle: S.t(context, widget.feature.descriptionKey),
              trailing: _DashboardFeatureStatusBadge(
                label: S.t(context, 'featureAvailable'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: Text(
                    S.t(context, 'recordsTitle'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _enable,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: const StadiumBorder(),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(S.t(context, 'enableShort')),
                    ),
                    const SizedBox(width: 7),
                    FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => _openFeatureDetail(context, widget.feature),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: scheme.surfaceContainerHighest,
                        foregroundColor: scheme.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(S.t(context, 'openShort')),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardFeatureStatusBadge extends StatelessWidget {
  const _DashboardFeatureStatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Container(
      constraints: const BoxConstraints(maxWidth: 142),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

String _dashboardFeatureActionKey(
  HealthFeature feature,
  Map<String, Object?>? recordSummary, {
  required bool hasBmi,
}) => switch (feature.key) {
  'health_vitals' => 'dashboardAddReading',
  'weight_bmi' => hasBmi ? 'dashboardViewBmi' : 'dashboardAddMeasurements',
  'health_journal' => 'dashboardAddNote',
  'prescription_locker' => 'dashboardAddPrescription',
  'medicine_cabinet' => 'dashboardManageMedicines',
  'document_vault' => 'dashboardAddDocument',
  'appointments' => 'dashboardAddAppointment',
  'family_calendar' => 'dashboardOpenCalendar',
  'emergency_card' =>
    ((recordSummary?['record_count'] as num?)?.toInt() ?? 0) == 0
        ? 'dashboardAddEmergency'
        : 'dashboardViewEmergency',
  'step_counter' => 'dashboardLogSteps',
  'sleep_tracker' => 'dashboardLogSleep',
  'meal_diary' => 'dashboardLogMeal',
  'vaccinations' => 'dashboardAddVaccine',
  'health_reports' => 'dashboardViewReports',
  'medical_expenses' => 'dashboardAddExpense',
  _ => 'openFeature',
};

void _openDashboardFeatureAction(
  BuildContext context,
  WidgetRef ref,
  HealthFeature feature,
  _DashboardHealthData data, {
  String? actionKey,
}) {
  if (feature.key == 'medicine_cabinet') {
    final destination = switch (actionKey) {
      'dashboardAddCabinetMedicine' => const MedicineFormPage(),
      'dashboardRecordRefill' => const RefillManagementPage(),
      _ => const MedicinesPage(),
    };
    Navigator.push(context, MaterialPageRoute(builder: (_) => destination));
    return;
  }
  if (feature.key == 'health_reports' ||
      feature.key == 'weight_bmi' ||
      feature.key == 'family_calendar' ||
      (feature.key == 'emergency_card' &&
          ((data.recordSummaries[feature.key]?['record_count'] as num?)
                      ?.toInt() ??
                  0) >
              0)) {
    _openEnabledFeature(context, ref, feature);
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          HealthFeatureRecordsPage(feature: feature, initialAdd: true),
    ),
  );
}

class _EnabledHealthFeatureCard extends StatelessWidget {
  const _EnabledHealthFeatureCard({
    required this.feature,
    required this.dragIndex,
    required this.dashboardScrollable,
    required this.summary,
    this.summaryDetail,
    required this.stepRecords,
    required this.sleepRecords,
    required this.mealRecords,
    required this.vaccinationRecords,
    required this.expenseRecords,
    required this.familyCalendarRecords,
    required this.familyMemberName,
    required this.stepGoal,
    required this.stepMemberId,
    required this.stepHeightCm,
    required this.stepWeightKg,
    required this.actionKey,
    this.secondaryActionKey,
    required this.recordCount,
    required this.collapsed,
    this.canCollapse = true,
    required this.pinned,
    required this.showDragHandle,
    required this.onToggleCollapsed,
    required this.onTogglePinned,
    required this.onOpenFeature,
    required this.onAction,
    this.onSecondaryAction,
    this.onAddEvent,
  });

  final HealthFeature feature;
  final int dragIndex;
  final ScrollableState? dashboardScrollable;
  final String summary;
  final String? summaryDetail;
  final List<Map<String, Object?>> stepRecords;
  final List<Map<String, Object?>> sleepRecords;
  final List<Map<String, Object?>> mealRecords;
  final List<Map<String, Object?>> vaccinationRecords;
  final List<Map<String, Object?>> expenseRecords;
  final List<Map<String, Object?>> familyCalendarRecords;
  final String familyMemberName;
  final int stepGoal;
  final int stepMemberId;
  final double? stepHeightCm;
  final double? stepWeightKg;
  final String actionKey;
  final String? secondaryActionKey;
  final int recordCount;
  final bool collapsed;
  final bool canCollapse;
  final bool pinned;
  final bool showDragHandle;
  final VoidCallback onToggleCollapsed;
  final VoidCallback onTogglePinned;
  final VoidCallback onOpenFeature;
  final VoidCallback onAction;
  final VoidCallback? onSecondaryAction;
  final VoidCallback? onAddEvent;

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(context, feature.category);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final headerSubtitleKey = switch (feature.key) {
      'medical_expenses' => 'medicalExpensesDashboardSubtitle',
      'family_calendar' => 'familyCalendarDashboardSubtitle',
      'sleep_tracker' ||
      'meal_diary' ||
      'vaccinations' => feature.descriptionKey,
      _ => _categoryTitleKey(feature.category),
    };
    return Card(
      color: isLight ? null : neonSurface,
      elevation: isLight ? .5 : 1,
      shadowColor: isLight
          ? const Color(0x140D9488)
          : color.withValues(alpha: .06),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DashboardFeatureHeader(
              icon: feature.icon,
              title: S.t(context, feature.nameKey),
              subtitle: collapsed && canCollapse
                  ? summary
                  : S.t(context, headerSubtitleKey),
              leadingVisual: _AnimatedHealthFeatureGraphic(
                icon: feature.icon,
                color: color,
                animate: !collapsed || !canCollapse,
                scrollable: dashboardScrollable,
              ),
              dragIndex: dragIndex,
              showDragHandle: showDragHandle,
              onTitleTap: canCollapse ? onToggleCollapsed : null,
              semanticSummary: summary,
              trailing: PopupMenuButton<String>(
                tooltip: S.t(context, 'openFeature'),
                onSelected: (value) {
                  if (value == 'pin') {
                    onTogglePinned();
                  } else {
                    onOpenFeature();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'open',
                    child: Row(
                      children: [
                        const Icon(Icons.open_in_new_rounded, size: 19),
                        const SizedBox(width: 10),
                        Text(S.t(context, 'openFeature')),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'pin',
                    child: Row(
                      children: [
                        Icon(
                          pinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          S.t(context, pinned ? 'unpinFeature' : 'pinFeature'),
                        ),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer
                        .withValues(alpha: .28),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: .14),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.more_horiz_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 22,
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: collapsed && canCollapse
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        if (feature.key == 'step_counter') ...[
                          _DashboardStepCounter(
                            records: stepRecords,
                            dailyGoal: stepGoal,
                            memberId: stepMemberId,
                            heightCm: stepHeightCm,
                            weightKg: stepWeightKg,
                            onLogSteps: onAction,
                          ),
                        ] else if (feature.key == 'sleep_tracker') ...[
                          _SleepTrackerDashboardSummary(
                            records: sleepRecords,
                            footerAction: FilledButton.icon(
                              onPressed: onAction,
                              icon: const Icon(Icons.add_rounded, size: 19),
                              label: Text(S.t(context, 'dashboardLogSleep')),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ] else if (feature.key == 'meal_diary') ...[
                          _MealDiaryDashboardSummary(
                            records: mealRecords,
                            footerAction: FilledButton.icon(
                              onPressed: onAction,
                              icon: const Icon(Icons.add_rounded, size: 19),
                              label: Text(S.t(context, 'dashboardLogMeal')),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ] else if (feature.key == 'vaccinations') ...[
                          _VaccinationDashboardSummary(
                            records: vaccinationRecords,
                            footerAction: FilledButton.icon(
                              onPressed: onAction,
                              icon: const Icon(Icons.add_rounded, size: 19),
                              label: Text(S.t(context, 'dashboardAddVaccine')),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ] else if (feature.key == 'medical_expenses') ...[
                          _MedicalExpenseDashboardSummary(
                            records: expenseRecords,
                            footerAction: FilledButton.icon(
                              onPressed: onAction,
                              icon: const Icon(Icons.add_rounded, size: 19),
                              label: Text(S.t(context, 'dashboardAddExpense')),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ] else if (feature.key == 'family_calendar') ...[
                          _FamilyCalendarDashboardSummary(
                            records: familyCalendarRecords,
                            memberName: familyMemberName,
                            onOpenCalendar: onAction,
                            footerAction: FilledButton.icon(
                              onPressed: onAddEvent ?? onAction,
                              icon: const Icon(Icons.add_rounded, size: 19),
                              label: Text(
                                S.t(
                                  context,
                                  familyCalendarRecords.isEmpty
                                      ? 'familyCalendarAddFirstEvent'
                                      : 'familyCalendarAddEvent',
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ] else ...[
                          _FeatureDashboardSpotlight(
                            feature: feature,
                            color: color,
                            summary: summary,
                            supportingText: summaryDetail,
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 4,
                            runSpacing: 0,
                            children: [
                              if (secondaryActionKey != null &&
                                  onSecondaryAction != null)
                                TextButton.icon(
                                  onPressed: onSecondaryAction,
                                  icon: Icon(
                                    _dashboardActionIcon(
                                      feature,
                                      recordCount,
                                      actionKey: secondaryActionKey,
                                    ),
                                    size: 16,
                                  ),
                                  label: Text(
                                    S.t(context, secondaryActionKey!),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: color,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                ),
                              TextButton.icon(
                                onPressed: onAction,
                                icon: Icon(
                                  _dashboardActionIcon(
                                    feature,
                                    recordCount,
                                    actionKey: actionKey,
                                  ),
                                  size: 16,
                                ),
                                label: Text(S.t(context, actionKey)),
                                style: TextButton.styleFrom(
                                  foregroundColor: color,
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
            ),
            if (collapsed && canCollapse) ...[
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: onAction,
                  icon: Icon(
                    _dashboardActionIcon(
                      feature,
                      recordCount,
                      actionKey: actionKey,
                    ),
                    size: 16,
                  ),
                  label: Text(S.t(context, actionKey)),
                  style: TextButton.styleFrom(
                    foregroundColor: color,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

IconData _dashboardActionIcon(
  HealthFeature feature,
  int recordCount, {
  String? actionKey,
}) {
  if (feature.key == 'medicine_cabinet' &&
      actionKey == 'dashboardRecordRefill') {
    return Icons.add_shopping_cart_outlined;
  }
  if (feature.key == 'medicine_cabinet' &&
      actionKey == 'dashboardReviewExpiry') {
    return Icons.event_outlined;
  }
  return switch (feature.key) {
    'weight_bmi' => Icons.monitor_weight_outlined,
    'medicine_cabinet' => Icons.medication_outlined,
    'health_reports' => Icons.insights_rounded,
    'family_calendar' => Icons.calendar_month_outlined,
    'emergency_card' when recordCount > 0 => Icons.visibility_outlined,
    'emergency_card' => Icons.add_rounded,
    _ => Icons.add_rounded,
  };
}

class _SleepTrackerDashboardSummary extends StatelessWidget {
  const _SleepTrackerDashboardSummary({
    required this.records,
    required this.footerAction,
  });

  final List<Map<String, Object?>> records;
  final Widget footerAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final record = records.isEmpty ? null : records.first;
    final metadata = record == null
        ? const <String, Object?>{}
        : _recordMetadata(record);
    final bedtimeMinutes = int.tryParse('${metadata['bedtime_minutes'] ?? ''}');
    final wakeMinutes = int.tryParse('${metadata['wake_minutes'] ?? ''}');
    String timeValue(int? minutes) {
      if (minutes == null || minutes < 0 || minutes >= 24 * 60) {
        return S.t(context, 'sleepNotLogged');
      }
      return TimeOfDay(
        hour: minutes ~/ 60,
        minute: minutes % 60,
      ).format(context);
    }

    int? durationMinutes;
    if (bedtimeMinutes != null && wakeMinutes != null) {
      final difference = wakeMinutes - bedtimeMinutes;
      durationMinutes = difference <= 0 ? difference + 24 * 60 : difference;
    } else {
      final value = (record?['value'] as num?)?.toDouble();
      if (value != null && value.isFinite && value > 0 && value <= 24) {
        durationMinutes = (value * 60).round();
      }
    }
    final duration =
        durationMinutes == null ||
            durationMinutes <= 0 ||
            durationMinutes > 24 * 60
        ? S.t(context, 'sleepNotLogged')
        : S
              .t(context, 'sleepDurationValue')
              .replaceFirst('{hours}', '${durationMinutes ~/ 60}')
              .replaceFirst(
                '{minutes}',
                (durationMinutes % 60).toString().padLeft(2, '0'),
              );
    final recordedAt = DateTime.tryParse(
      record?['recorded_at'] as String? ?? '',
    )?.toLocal();
    final lastRecorded = record == null
        ? S.t(context, 'noSleepLoggedYet')
        : recordedAt == null
        ? S.t(context, 'sleepDateUnavailable')
        : localizedDateFormat(context, 'd MMM y').format(recordedAt);
    final tileColors = [
      scheme.secondary,
      const Color(0xFF8B5CF6),
      scheme.primary,
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _SleepDashboardMetricTile(
                label: S.t(context, 'sleepBedtime'),
                value: timeValue(bedtimeMinutes),
                icon: Icons.bedtime_outlined,
                color: tileColors[0],
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _SleepDashboardMetricTile(
                label: S.t(context, 'sleepWakeTime'),
                value: timeValue(wakeMinutes),
                icon: Icons.wb_twilight_rounded,
                color: tileColors[1],
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _SleepDashboardMetricTile(
                label: S.t(context, 'sleepDuration'),
                value: duration,
                icon: Icons.nights_stay_outlined,
                color: tileColors[2],
                isDark: isDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              scheme.primary.withValues(alpha: isDark ? .13 : .055),
              scheme.surface,
            ),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: isDark ? .2 : .1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.calendar_month_outlined,
                  color: scheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      S.t(context, 'lastRecorded'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    Text(
                      lastRecorded,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              footerAction,
            ],
          ),
        ),
      ],
    );
  }
}

class _SleepDashboardMetricTile extends StatelessWidget {
  const _SleepDashboardMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: isDark ? .19 : .09),
          scheme.surface,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 13,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicalExpenseDashboardSummary extends StatelessWidget {
  const _MedicalExpenseDashboardSummary({
    required this.records,
    required this.footerAction,
  });

  final List<Map<String, Object?>> records;
  final Widget footerAction;

  static const _categories = <(String, IconData, Color)>[
    ('expenseMedicine', Icons.medication_outlined, Color(0xFF21A582)),
    ('expenseConsultation', Icons.medical_services_outlined, Color(0xFF278ED1)),
    ('expenseLab', Icons.science_outlined, Color(0xFF9661D1)),
    ('expenseHospital', Icons.local_hospital_outlined, Color(0xFFE39B32)),
  ];

  Map<String, int> _categoryCounts() {
    final counts = <String, int>{
      for (final category in _categories) category.$1: 0,
    };
    for (final record in records) {
      final category = record['category'] as String?;
      if (category != null && counts.containsKey(category)) {
        counts.update(category, (count) => count + 1);
      }
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final counts = _categoryCounts();
    final footerTitle = records.isEmpty
        ? S.t(context, 'expenseNoRecordsYet')
        : S
              .t(context, 'expenseRecordsCount')
              .replaceFirst('{count}', '${records.length}');
    final footerHint = records.isEmpty
        ? S.t(context, 'expenseDashboardHint')
        : S.t(context, 'expenseSavedLocallyHint');

    Widget categoryTile((String, IconData, Color) category) {
      return Expanded(
        child: _MedicalExpenseCategoryTile(
          label: S.t(context, category.$1),
          count: S
              .t(context, 'expenseCategoryRecordCount')
              .replaceFirst('{count}', '${counts[category.$1] ?? 0}'),
          icon: category.$2,
          color: category.$3,
          isDark: isDark,
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (var index = 0; index < _categories.length; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              categoryTile(_categories[index]),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              scheme.primary.withValues(alpha: isDark ? .13 : .055),
              scheme.surface,
            ),
            borderRadius: BorderRadius.circular(17),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final details = Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: isDark ? .2 : .1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.receipt_long_outlined,
                      color: scheme.primary,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          footerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          footerHint,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    details,
                    const SizedBox(height: 9),
                    Align(
                      alignment: Alignment.centerRight,
                      child: footerAction,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 12),
                  footerAction,
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MedicalExpenseCategoryTile extends StatelessWidget {
  const _MedicalExpenseCategoryTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  final String label;
  final String count;
  final IconData icon;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 112;
        final text = Column(
          crossAxisAlignment: compact
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: compact ? TextAlign.center : TextAlign.start,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: compact ? 10 : null,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              count,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: compact ? TextAlign.center : TextAlign.start,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: compact ? 9 : null,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );
        return Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 10,
            vertical: compact ? 7 : 10,
          ),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              color.withValues(alpha: isDark ? .17 : .085),
              scheme.surface,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: compact
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: color, size: 22),
                    const SizedBox(height: 4),
                    text,
                  ],
                )
              : Row(
                  children: [
                    Icon(icon, color: color, size: 25),
                    const SizedBox(width: 8),
                    Expanded(child: text),
                  ],
                ),
        );
      },
    );
  }
}

class _VaccinationDashboardSummary extends StatelessWidget {
  const _VaccinationDashboardSummary({
    required this.records,
    required this.footerAction,
  });

  final List<Map<String, Object?>> records;
  final Widget footerAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final today = DateUtils.dateOnly(DateTime.now());
    final upcoming = <({DateTime date, Map<String, Object?> record})>[];
    var remindersOn = false;
    for (final record in records) {
      final metadata = _recordMetadata(record);
      final date = DateTime.tryParse(metadata['next_dose_at'] as String? ?? '')
          ?.toLocal();
      if (date != null && !DateUtils.dateOnly(date).isBefore(today)) {
        upcoming.add((date: date, record: record));
        if (metadata['reminder_enabled'] == true) remindersOn = true;
      }
    }
    upcoming.sort((a, b) => a.date.compareTo(b.date));
    final nextDose = upcoming.isEmpty ? null : upcoming.first.date;
    final doseLabel = nextDose == null
        ? S.t(context, 'noUpcomingDose')
        : localizedDateFormat(context, 'd MMM').format(nextDose);
    final countLabel = S
        .t(context, 'vaccinationRecordsCount')
        .replaceFirst('{count}', '${records.length}');
    final footerTitle = records.isEmpty
        ? S.t(context, 'vaccinationNoRecordsYet')
        : countLabel;
    final footerHint = records.isEmpty
        ? S.t(context, 'vaccinationDashboardHint')
        : S.t(context, 'vaccinationSavedLocallyHint');

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _SleepDashboardMetricTile(
                label: S.t(context, 'vaccines'),
                value: '${records.length}',
                icon: Icons.health_and_safety_outlined,
                color: const Color(0xFF26A783),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _SleepDashboardMetricTile(
                label: S.t(context, 'upcomingDose'),
                value: doseLabel,
                icon: Icons.event_available_outlined,
                color: const Color(0xFF268ED1),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _SleepDashboardMetricTile(
                label: S.t(context, 'vaccineReminders'),
                value: S.t(context, remindersOn ? 'on' : 'off'),
                icon: remindersOn
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                color: const Color(0xFFE39B32),
                isDark: isDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              scheme.primary.withValues(alpha: isDark ? .13 : .055),
              scheme.surface,
            ),
            borderRadius: BorderRadius.circular(17),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final details = Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: isDark ? .2 : .1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.fact_check_outlined,
                      color: scheme.primary,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          footerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          footerHint,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    details,
                    const SizedBox(height: 9),
                    Align(
                      alignment: Alignment.centerRight,
                      child: footerAction,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 12),
                  footerAction,
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FamilyCalendarDashboardSummary extends StatelessWidget {
  const _FamilyCalendarDashboardSummary({
    required this.records,
    required this.memberName,
    required this.onOpenCalendar,
    required this.footerAction,
  });

  final List<Map<String, Object?>> records;
  final String memberName;
  final VoidCallback onOpenCalendar;
  final Widget footerAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final upcoming = <({DateTime date, Map<String, Object?> record})>[];
    for (final record in records) {
      final date = DateTime.tryParse(record['recorded_at'] as String? ?? '')
          ?.toLocal();
      if (date != null && !date.isBefore(now)) {
        upcoming.add((date: date, record: record));
      }
    }
    upcoming.sort((a, b) => a.date.compareTo(b.date));
    final nextEvent = upcoming.isEmpty ? null : upcoming.first;
    final upcomingCount = upcoming.length;
    final countLabel = S
        .t(
          context,
          upcomingCount == 1
              ? 'familyCalendarOneUpcomingEvent'
              : 'familyCalendarUpcomingEvents',
        )
        .replaceFirst('{count}', '$upcomingCount');
    final eventTitle = (nextEvent?.record['title'] as String?)?.trim();
    final footerTitle = nextEvent != null
        ? (eventTitle == null || eventTitle.isEmpty
              ? S.t(context, 'familyCalendarUpcomingEvent')
              : eventTitle)
        : records.isEmpty
        ? S.t(context, 'familyCalendarNoRecords')
        : S.t(context, 'familyCalendarNoUpcoming');
    final footerHint = nextEvent != null
        ? localizedDateFormat(context, 'd MMM · h:mm a').format(nextEvent.date)
        : records.isEmpty
        ? S.t(context, 'familyCalendarEmptyHint')
        : S.t(context, 'familyCalendarPastEventsHint');

    final upcomingTile = _SleepDashboardMetricTile(
      label: S.t(context, 'familyCalendarUpcomingLabel'),
      value: countLabel,
      icon: Icons.event_available_outlined,
      color: const Color(0xFFE65F72),
      isDark: isDark,
    );
    final memberTile = _SleepDashboardMetricTile(
      label: S.t(context, 'familyMember'),
      value: memberName,
      icon: Icons.groups_outlined,
      color: const Color(0xFF278ED1),
      isDark: isDark,
    );
    final stats = Row(
      children: [
        Expanded(child: upcomingTile),
        const SizedBox(width: 7),
        Expanded(child: memberTile),
      ],
    );

    final openCalendar = OutlinedButton.icon(
      onPressed: onOpenCalendar,
      icon: const Icon(Icons.calendar_month_outlined, size: 19),
      label: Text(S.t(context, 'dashboardOpenCalendar')),
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        side: BorderSide(color: scheme.primary.withValues(alpha: .55)),
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
      ),
    );

    final footerDetails = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: isDark ? .2 : .1),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(
            nextEvent == null
                ? Icons.calendar_month_outlined
                : Icons.event_available_rounded,
            color: scheme.primary,
            size: 24,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                footerTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 2),
              Text(
                footerHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 660) {
              return Row(
                children: [
                  Expanded(child: upcomingTile),
                  const SizedBox(width: 7),
                  Expanded(child: memberTile),
                  const SizedBox(width: 10),
                  openCalendar,
                ],
              );
            }
            return Column(
              children: [
                stats,
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: openCalendar),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              scheme.primary.withValues(alpha: isDark ? .13 : .055),
              scheme.surface,
            ),
            borderRadius: BorderRadius.circular(17),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    footerDetails,
                    const SizedBox(height: 9),
                    Align(
                      alignment: Alignment.centerRight,
                      child: footerAction,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: footerDetails),
                  const SizedBox(width: 12),
                  footerAction,
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MealDiaryDashboardSummary extends StatelessWidget {
  const _MealDiaryDashboardSummary({
    required this.records,
    required this.footerAction,
  });

  final List<Map<String, Object?>> records;
  final Widget footerAction;

  static const _mealTypes = <(String, IconData, Color)>[
    ('breakfast', Icons.soup_kitchen_rounded, Color(0xFFE3A03D)),
    ('lunch', Icons.room_service_rounded, Color(0xFF2497D5)),
    ('dinner', Icons.restaurant_rounded, Color(0xFF9A63D5)),
    ('snack', Icons.local_cafe_rounded, Color(0xFF25A97B)),
  ];

  Map<String, int> _todayCounts() {
    final today = DateUtils.dateOnly(DateTime.now());
    final counts = <String, int>{for (final type in _mealTypes) type.$1: 0};
    for (final record in records) {
      final recordedAt = DateTime.tryParse(
        record['recorded_at'] as String? ?? '',
      )?.toLocal();
      if (recordedAt == null || DateUtils.dateOnly(recordedAt) != today) {
        continue;
      }
      final category = record['category'] as String?;
      if (category != null && counts.containsKey(category)) {
        counts.update(category, (count) => count + 1);
      }
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final counts = _todayCounts();
    final total = counts.values.fold<int>(0, (sum, count) => sum + count);
    final todayLabel = total == 1
        ? S.t(context, 'mealOneLoggedToday')
        : S.t(context, 'mealManyLoggedToday').replaceFirst('{count}', '$total');
    final footerTitle = records.isEmpty
        ? S.t(context, 'mealNoRecordsYet')
        : total == 0
        ? S.t(context, 'mealNoMealsToday')
        : todayLabel;
    final footerHint = records.isEmpty
        ? S.t(context, 'mealDashboardHint')
        : total == 0
        ? S.t(context, 'mealNoMealsTodayHint')
        : S.t(context, 'mealSavedLocallyHint');

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final ringSize = constraints.maxWidth < 350 ? 76.0 : 92.0;
            return Row(
              children: [
                for (var index = 0; index < _mealTypes.length; index++) ...[
                  Expanded(
                    child: _MealDashboardTypeTile(
                      type: _mealTypes[index],
                      count: counts[_mealTypes[index].$1] ?? 0,
                      isDark: isDark,
                    ),
                  ),
                  if (index < _mealTypes.length - 1) const SizedBox(width: 4),
                ],
                const SizedBox(width: 7),
                Container(
                  width: 1,
                  height: ringSize - 4,
                  color: scheme.outlineVariant.withValues(alpha: .7),
                ),
                const SizedBox(width: 7),
                _MealDashboardTodayRing(
                  total: total,
                  todayLabel: S.t(context, 'today'),
                  mealsLoggedLabel: S.t(context, 'mealsLogged'),
                  size: ringSize,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              scheme.primary.withValues(alpha: isDark ? .13 : .055),
              scheme.surface,
            ),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: isDark ? .2 : .1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.calendar_month_rounded,
                  color: scheme.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      footerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      footerHint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              footerAction,
            ],
          ),
        ),
      ],
    );
  }
}

class _MealDashboardTypeTile extends StatelessWidget {
  const _MealDashboardTypeTile({
    required this.type,
    required this.count,
    required this.isDark,
  });

  final (String, IconData, Color) type;
  final int count;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          type.$3.withValues(alpha: isDark ? .2 : .095),
          scheme.surface,
        ),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(type.$2, color: type.$3, size: 19),
          const SizedBox(height: 3),
          Text(
            S.t(context, type.$1),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            S.t(context, 'mealRecordCount').replaceFirst('{count}', '$count'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 9,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

class _MealDashboardTodayRing extends StatelessWidget {
  const _MealDashboardTodayRing({
    required this.total,
    required this.todayLabel,
    required this.mealsLoggedLabel,
    required this.size,
  });

  final int total;
  final String todayLabel;
  final String mealsLoggedLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = size < 100;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: scheme.primary.withValues(alpha: .16),
            width: size > 120 ? 9 : 7,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              todayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: compact ? 9 : null,
              ),
            ),
            Text(
              '$total',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: compact ? 25 : null,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
            Text(
              mealsLoggedLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: compact ? 9 : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureDashboardSpotlight extends StatelessWidget {
  const _FeatureDashboardSpotlight({
    required this.feature,
    required this.color,
    required this.summary,
    this.supportingText,
  });

  final HealthFeature feature;
  final Color color;
  final String summary;
  final String? supportingText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spotlightColors = isDark
        ? [
            color.withValues(alpha: .17),
            scheme.surfaceContainerHighest.withValues(alpha: .65),
          ]
        : [
            Color.alphaBlend(
              color.withValues(alpha: .05),
              scheme.surfaceContainerHighest,
            ),
            scheme.surfaceContainerHigh,
          ];
    return Container(
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsetsDirectional.fromSTEB(13, 11, 10, 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: isDark ? .2 : .14)),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: spotlightColors,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: .45),
                            blurRadius: 5,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        S.t(context, 'featureSnapshot'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800, height: 1.15),
                ),
                const SizedBox(height: 4),
                Text(
                  supportingText ?? S.t(context, feature.descriptionKey),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _FeatureArtwork(feature: feature, color: color, size: 72),
        ],
      ),
    );
  }
}

class _FeatureArtwork extends StatelessWidget {
  const _FeatureArtwork({
    required this.feature,
    required this.color,
    required this.size,
  });

  final HealthFeature feature;
  final Color color;
  final double size;

  IconData get _accentIcon => switch (feature.key) {
    'health_vitals' => Icons.favorite_rounded,
    'weight_bmi' => Icons.show_chart_rounded,
    'health_journal' => Icons.sentiment_satisfied_alt_rounded,
    'prescription_locker' => Icons.description_rounded,
    'medicine_cabinet' => Icons.inventory_2_rounded,
    'document_vault' => Icons.search_rounded,
    'appointments' => Icons.schedule_rounded,
    'family_calendar' => Icons.groups_rounded,
    'emergency_card' => Icons.medical_services_rounded,
    'step_counter' => Icons.flag_rounded,
    'sleep_tracker' => Icons.star_rounded,
    'meal_diary' => Icons.restaurant_menu_rounded,
    'vaccinations' => Icons.verified_rounded,
    'health_reports' => Icons.show_chart_rounded,
    'medical_expenses' => Icons.currency_rupee_rounded,
    _ => Icons.auto_awesome_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(size * .29);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipRRect(
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: color.withValues(alpha: isDark ? .2 : .14),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: isDark ? .2 : .15),
                  color.withValues(alpha: isDark ? .07 : .055),
                ],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _FeatureArtworkPainter(color: color),
                  ),
                ),
                Positioned(
                  top: size * .09,
                  right: size * .1,
                  child: Container(
                    width: size * .59,
                    height: size * .59,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: isDark ? .13 : .11),
                      border: Border.all(
                        color: color.withValues(alpha: isDark ? .18 : .17),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: size * .18,
                  top: size * .2,
                  child: Icon(feature.icon, size: size * .37, color: color),
                ),
                Positioned(
                  left: size * .1,
                  bottom: size * .1,
                  child: Container(
                    width: size * .35,
                    height: size * .35,
                    decoration: BoxDecoration(
                      color: isDark
                          ? neonSurfaceRaised.withValues(alpha: .96)
                          : Colors.white.withValues(alpha: .92),
                      borderRadius: BorderRadius.circular(size * .14),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: .14),
                          blurRadius: size * .12,
                          offset: Offset(0, size * .035),
                        ),
                      ],
                    ),
                    child: Icon(_accentIcon, size: size * .21, color: color),
                  ),
                ),
                Positioned(
                  left: size * .18,
                  top: size * .16,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: size * .12,
                    color: neonLime.withValues(alpha: isDark ? .94 : .9),
                  ),
                ),
                Positioned(
                  right: size * .1,
                  bottom: size * .12,
                  child: Container(
                    width: size * .075,
                    height: size * .075,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .7),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureArtworkPainter extends CustomPainter {
  const _FeatureArtworkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final center = Offset(size.width * .67, size.height * .46);
    canvas.drawCircle(center, size.width * .34, paint);
    paint.color = color.withValues(alpha: .13);
    canvas.drawCircle(center, size.width * .44, paint);
    final dotPaint = Paint()..color = color.withValues(alpha: .35);
    for (var index = 0; index < 3; index++) {
      canvas.drawCircle(
        Offset(size.width * (.2 + index * .1), size.height * .72),
        size.width * .025,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FeatureArtworkPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AnimatedHealthFeatureGraphic extends StatefulWidget {
  const _AnimatedHealthFeatureGraphic({
    required this.icon,
    required this.color,
    required this.animate,
    required this.scrollable,
  });

  final IconData icon;
  final Color color;
  final bool animate;
  final ScrollableState? scrollable;

  @override
  State<_AnimatedHealthFeatureGraphic> createState() =>
      _AnimatedHealthFeatureGraphicState();
}

class _AnimatedHealthFeatureGraphicState
    extends State<_AnimatedHealthFeatureGraphic>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  ScrollPosition? _scrollPosition;
  bool _visible = true;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
      lowerBound: 0,
      upperBound: 1,
      value: .5,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    _attachScrollable(widget.animate ? widget.scrollable : null);
    if (widget.animate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateVisibility());
    }
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _AnimatedHealthFeatureGraphic oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollable != widget.scrollable) {
      _attachScrollable(widget.animate ? widget.scrollable : null);
    }
    if (oldWidget.animate != widget.animate) {
      _attachScrollable(widget.animate ? widget.scrollable : null);
      if (widget.animate) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _updateVisibility(),
        );
      }
    }
    if (oldWidget.animate != widget.animate ||
        oldWidget.scrollable != widget.scrollable) {
      _syncAnimation();
    }
  }

  void _attachScrollable(ScrollableState? scrollable) {
    final nextPosition = scrollable?.position;
    if (nextPosition == _scrollPosition) return;
    _scrollPosition?.removeListener(_updateVisibility);
    _scrollPosition = nextPosition;
    _scrollPosition?.addListener(_updateVisibility);
  }

  void _updateVisibility() {
    if (!mounted) return;
    final graphicBox = context.findRenderObject();
    final viewportBox = widget.scrollable?.context.findRenderObject();
    if (graphicBox is RenderBox && viewportBox is RenderBox) {
      try {
        final topLeft = graphicBox.localToGlobal(
          Offset.zero,
          ancestor: viewportBox,
        );
        _visible = (topLeft & graphicBox.size).overlaps(
          Offset.zero & viewportBox.size,
        );
      } catch (_) {
        _visible = true;
      }
    } else {
      _visible = true;
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    if (!mounted) return;
    if (widget.animate && _visible && !_reducedMotion) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      if (_controller.isAnimating) _controller.stop();
      if ((_controller.value - .5).abs() > .001) _controller.value = .5;
    }
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_updateVisibility);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 54,
    height: 54,
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final progress = _controller.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: .94 + progress * .08,
              child: Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: .11),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.color.withValues(alpha: .16 + progress * .16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withValues(
                        alpha: .04 + progress * .07,
                      ),
                      blurRadius: 7 + progress * 5,
                    ),
                  ],
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(0, -1.5 * progress),
              child: Icon(widget.icon, color: widget.color, size: 24),
            ),
            Positioned(
              right: 2,
              top: 4 + progress * 2,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 11,
                color: neonLime.withValues(alpha: .72 + progress * .28),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _FeatureCountPill extends StatelessWidget {
  const _FeatureCountPill({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final int value;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: .55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    ),
  );
}

class _SuggestedFeatureTile extends StatelessWidget {
  const _SuggestedFeatureTile({
    required this.feature,
    required this.reasonKey,
    required this.enabled,
    required this.onTap,
    required this.onDismiss,
  });
  final HealthFeature feature;
  final String reasonKey;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(context, feature.category);
    return Card(
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.surfaceContainerHighest
          .withValues(alpha: .42),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 10, 4, 10),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _FeatureArtwork(feature: feature, color: color, size: 46),
                  if (enabled)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.t(context, feature.nameKey),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      S.t(context, reasonKey),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      S.t(context, enabled ? 'openFeature' : 'exploreFeature'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: S.t(context, 'dismissSuggestion'),
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _openFeatureList(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => const HealthFeatureListPage()),
);

void _openFeatureDetail(BuildContext context, HealthFeature feature) =>
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HealthFeatureDetailPage(feature: feature),
      ),
    );

class HealthFeatureListPage extends ConsumerStatefulWidget {
  const HealthFeatureListPage({super.key});
  @override
  ConsumerState<HealthFeatureListPage> createState() =>
      _HealthFeatureListPageState();
}

class _HealthFeatureListPageState extends ConsumerState<HealthFeatureListPage> {
  String _query = '';
  HealthFeatureCategory? _category;
  late Future<_HealthDiscovery> _future;
  @override
  void initState() {
    super.initState();
    _future = _loadHealthDiscovery(ref.read(databaseProvider));
  }

  Future<void> _reload() async {
    setState(() => _future = _loadHealthDiscovery(ref.read(databaseProvider)));
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(refreshProvider, (_, _) => _reload());
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, 'allHealthFeatures')),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: S.t(context, 'refreshSuggestions'),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: FutureBuilder<_HealthDiscovery>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return _FriendlyFeatureError(onRetry: _reload);
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                final data = snapshot.data!;
                final filtered = healthFeatures.where((feature) {
                  final matchesCategory =
                      _category == null || feature.category == _category;
                  final q = _query.trim().toLowerCase();
                  final matchesText =
                      q.isEmpty ||
                      S.t(context, feature.nameKey).toLowerCase().contains(q) ||
                      S
                          .t(context, feature.descriptionKey)
                          .toLowerCase()
                          .contains(q);
                  return matchesCategory && matchesText;
                }).toList();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: S.t(context, 'searchRecords'),
                      ),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _CategoryFilter(
                            label: S.t(context, 'allFeatures'),
                            selected: _category == null,
                            onTap: () => setState(() => _category = null),
                          ),
                          for (final category in HealthFeatureCategory.values)
                            _CategoryFilter(
                              label: S.t(context, _categoryTitleKey(category)),
                              selected: _category == category,
                              onTap: () => setState(() => _category = category),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...filtered.map(
                      (feature) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _FeatureListCard(
                          feature: feature,
                          enabled: data.enabled(feature),
                          recordCount: data.counts[feature.key] ?? 0,
                          onTap: () => _openFeatureDetail(context, feature),
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      EmptyPanel(
                        icon: Icons.search_off_rounded,
                        title: S.t(context, 'noRecordsYet'),
                        subtitle: S.t(context, 'noHealthSuggestions'),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryFilter extends StatelessWidget {
  const _CategoryFilter({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 7),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    ),
  );
}

class _FeatureListCard extends StatelessWidget {
  const _FeatureListCard({
    required this.feature,
    required this.enabled,
    required this.recordCount,
    required this.onTap,
  });
  final HealthFeature feature;
  final bool enabled;
  final int recordCount;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(context, feature.category);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FeatureArtwork(feature: feature, color: color, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            S.t(context, feature.nameKey),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      S.t(context, feature.descriptionKey),
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: enabled
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                enabled
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: 14,
                                color: enabled
                                    ? Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer
                                    : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                S.t(
                                  context,
                                  enabled
                                      ? 'featureEnabled'
                                      : 'featureAvailable',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: enabled
                                      ? Theme.of(context)
                                            .colorScheme
                                            .onPrimaryContainer
                                      : Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _CategoryBadge(
                          label: S.t(
                            context,
                            _categoryTitleKey(feature.category),
                          ),
                          color: color,
                        ),
                        if (recordCount > 0)
                          Text(
                            '$recordCount ${S.t(context, 'records')}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        S.t(context, enabled ? 'openFeature' : 'enableFeature'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
    ),
  );
}

class HealthFeatureDetailPage extends ConsumerStatefulWidget {
  const HealthFeatureDetailPage({super.key, required this.feature});
  final HealthFeature feature;
  @override
  ConsumerState<HealthFeatureDetailPage> createState() =>
      _HealthFeatureDetailPageState();
}

class _HealthFeatureDetailPageState
    extends ConsumerState<HealthFeatureDetailPage> {
  bool _busy = false;
  Future<void> _enable() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(databaseProvider)
          .setHealthFeatureEnabled(widget.feature.key, true);
      if (const {
        'appointments',
        'family_calendar',
        'vaccinations',
      }.contains(widget.feature.key)) {
        await ref.read(notificationServiceProvider).rebuildSchedules();
      }
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) showMessage(context, S.t(context, 'featureEnabledMessage'));
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'errorLoadingRecords'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disable() async {
    final okay = await confirmAction(
      context,
      title: S.t(context, 'disableFeatureQuestion'),
      message: S.t(context, 'disableFeatureDescription'),
      confirm: S.t(context, 'disableFeature'),
    );
    if (!okay || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(databaseProvider)
          .setHealthFeatureEnabled(widget.feature.key, false);
      await ref
          .read(notificationServiceProvider)
          .cancelHealthFeatureReminders(widget.feature.key);
      await ref.read(notificationServiceProvider).rebuildSchedules();
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) showMessage(context, S.t(context, 'featureDisabledMessage'));
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'errorLoadingRecords'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feature = widget.feature;
    final color = _categoryColor(context, feature.category);
    final settings = ref.watch(refreshProvider);
    return FutureBuilder<bool>(
      key: ValueKey('$settings-${feature.key}'),
      future: feature.core
          ? Future.value(true)
          : ref.read(databaseProvider).healthFeatureEnabled(feature.key),
      builder: (context, snapshot) {
        final enabled = feature.core || snapshot.data == true;
        return Scaffold(
          appBar: AppBar(title: Text(S.t(context, feature.nameKey))),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: .13),
                                borderRadius: BorderRadius.circular(27),
                              ),
                              child: Icon(feature.icon, size: 42, color: color),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              S.t(context, feature.nameKey),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              S.t(context, feature.descriptionKey),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _CategoryBadge(
                              label: S.t(
                                context,
                                _categoryTitleKey(feature.category),
                              ),
                              color: color,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.cardStack),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.t(context, 'featureBenefits'),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 10),
                            for (final text in _featureBenefits(
                              context,
                              feature,
                            ))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.check_rounded,
                                      size: 19,
                                      color: color,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(text)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.cardStack),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.offline_bolt_rounded,
                              color: color,
                            ),
                            title: Text(S.t(context, 'offlineFeature')),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(
                              Icons.lock_outline_rounded,
                              color: color,
                            ),
                            title: Text(S.t(context, 'featurePermissions')),
                            subtitle: Text(
                              S.t(
                                context,
                                feature.key == 'step_counter'
                                    ? 'stepPermissionDetails'
                                    : 'featureNoPermission',
                              ),
                            ),
                          ),
                          if (feature.key == 'step_counter')
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              child: Text(
                                S.t(context, 'manualStepsNote'),
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (enabled)
                      FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _openEnabledFeature(context, ref, feature),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: Text(S.t(context, 'openFeature')),
                      )
                    else
                      FilledButton.icon(
                        onPressed: _busy ? null : _enable,
                        icon: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.add_rounded),
                        label: Text(
                          _busy
                              ? S.t(context, 'saving')
                              : S.t(context, 'enableFeature'),
                        ),
                      ),
                    if (enabled && !feature.core)
                      TextButton.icon(
                        onPressed: _busy ? null : _disable,
                        icon: const Icon(Icons.pause_circle_outline_rounded),
                        label: Text(S.t(context, 'disableFeature')),
                      ),
                    if (feature.core)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          S.t(context, 'featureEnabled'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

List<String> _featureBenefits(BuildContext context, HealthFeature feature) {
  if (feature.categories.isNotEmpty)
    return feature.categories.take(6).map((key) => S.t(context, key)).toList();
  return switch (feature.key) {
    'weight_bmi' => [
      S.t(context, 'bmiTitle'),
      S.t(context, 'weight'),
      S.t(context, 'recordHistory'),
    ],
    'medicine_cabinet' => [
      S.t(context, 'medicines'),
      S.t(context, 'refills'),
      S.t(context, 'lowStock'),
    ],
    'health_reports' => [
      S.t(context, 'medicationAdherence'),
      S.t(context, 'waterRecorded'),
      S.t(context, 'exportReport'),
    ],
    'emergency_card' => [
      S.t(context, 'bloodGroup'),
      S.t(context, 'allergies'),
      S.t(context, 'emergencyContacts'),
      S.t(context, 'currentMedicines'),
    ],
    'step_counter' => [
      S.t(context, 'stepCount'),
      S.t(context, 'dailyStepGoal'),
      S.t(context, 'recordHistory'),
    ],
    'sleep_tracker' => [
      S.t(context, 'sleepBedtime'),
      S.t(context, 'sleepWakeTime'),
      S.t(context, 'sleepDuration'),
    ],
    _ => [S.t(context, feature.descriptionKey)],
  };
}

void _openEnabledFeature(
  BuildContext context,
  WidgetRef ref,
  HealthFeature feature,
) {
  switch (feature.key) {
    case 'medicine_cabinet':
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HealthFeatureRecordsPage(feature: feature),
        ),
      );
    case 'health_reports':
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ReportsPage()),
      );
    case 'weight_bmi':
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const _BmiFeaturePage()),
      );
    default:
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HealthFeatureRecordsPage(feature: feature),
        ),
      );
  }
}

class _BmiFeaturePage extends ConsumerWidget {
  const _BmiFeaturePage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(selectedMemberProvider);
    final members =
        ref.watch(familyMembersProvider).value ??
        const <Map<String, Object?>>[];
    return Scaffold(
      appBar: AppBar(title: Text(S.t(context, 'weightBmiTracker'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(S.t(context, 'weightBmiDesc')),
              ),
            ),
            BmiCard(
              memberId:
                  member ?? (members.isEmpty ? 1 : members.first['id'] as int),
              fallbackMembers: members,
            ),
            const SizedBox(height: 12),
            HealthFeatureRecordsPage(
              feature: healthFeature('weight_bmi'),
              embedded: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _FriendlyFeatureError extends StatelessWidget {
  const _FriendlyFeatureError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 38),
          const SizedBox(height: 10),
          Text(S.t(context, 'errorLoadingRecords')),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(S.t(context, 'bmiRetry')),
          ),
        ],
      ),
    ),
  );
}

class HealthFeatureRecordsPage extends ConsumerStatefulWidget {
  const HealthFeatureRecordsPage({
    super.key,
    required this.feature,
    this.embedded = false,
    this.initialAdd = false,
    this.initialCategory,
  });
  final HealthFeature feature;
  final bool embedded;
  final bool initialAdd;
  final String? initialCategory;
  @override
  ConsumerState<HealthFeatureRecordsPage> createState() =>
      _HealthFeatureRecordsPageState();
}

class _HealthFeatureRecordsPageState
    extends ConsumerState<HealthFeatureRecordsPage> {
  late Future<List<Map<String, Object?>>> _records;
  String _search = '';
  String? _vitalFilter;
  String? _categoryFilter;
  @override
  void initState() {
    super.initState();
    _categoryFilter = widget.initialCategory;
    _records = _load();
    if (widget.initialAdd && !widget.embedded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _edit();
      });
    }
  }

  Future<List<Map<String, Object?>>> _load() async {
    final db = ref.read(databaseProvider);
    var memberId = ref.read(selectedMemberProvider);
    if (memberId == null) memberId = await db.ensureStarterProfile();
    return db.healthRecords(
      featureKey: widget.feature.key,
      memberId: memberId,
      search: _search,
    );
  }

  void _reload() {
    if (mounted) setState(() => _records = _load());
  }

  Future<void> _edit([Map<String, Object?>? record]) async {
    var member = ref.read(selectedMemberProvider);
    if (member == null)
      member = await ref.read(databaseProvider).ensureStarterProfile();
    if (!mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => HealthRecordEditorPage(
          feature: widget.feature,
          memberId: member!,
          record: record,
        ),
      ),
    );
    if (saved == true && mounted) {
      _reload();
      ref.read(refreshProvider.notifier).refresh();
      showMessage(context, S.t(context, 'recordSaved'));
    }
  }

  Future<void> _delete(Map<String, Object?> record) async {
    final okay = await confirmAction(
      context,
      title: S.t(context, 'deleteRecordQuestion'),
      message: S.t(context, 'deleteRecordDescription'),
      confirm: S.t(context, 'delete'),
    );
    if (!okay || !mounted) return;
    try {
      await ref.read(databaseProvider).deleteHealthRecord(record['id'] as int);
      final path = record['attachment_path'] as String?;
      if (path != null) await _deletePrivateAttachment(path);
      if (widget.feature.key == 'appointments' ||
          widget.feature.key == 'family_calendar' ||
          widget.feature.key == 'vaccinations') {
        await ref.read(notificationServiceProvider).rebuildSchedules();
      }
      _reload();
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) showMessage(context, S.t(context, 'recordDeleted'));
    } catch (_) {
      if (mounted) showMessage(context, S.t(context, 'errorLoadingRecords'));
    }
  }

  Future<void> _deletePrivateAttachment(String path) async {
    final directory = await getApplicationDocumentsDirectory();
    final privateRoot = p.join(directory.path, 'app_media') + p.separator;
    if (p.normalize(path).startsWith(p.normalize(privateRoot)) &&
        await File(path).exists()) {
      await File(path).delete();
    }
  }

  Set<String> _categoryAliases(String category) => switch (category) {
    'prescriptions' => const {'prescriptions', 'prescription'},
    'labReports' => const {'labReports', 'labReport'},
    'medicalRecords' => const {'medicalRecords', 'otherDocument'},
    'scansDocuments' => const {'scansDocuments', 'imaging'},
    _ => {category},
  };

  bool get _hasCategoryFilters =>
      widget.feature.key == 'prescription_locker' ||
      widget.feature.key == 'document_vault' ||
      widget.feature.key == 'appointments';

  Map<String, Object?> _recordMetadata(Map<String, Object?> record) {
    try {
      final decoded = jsonDecode(record['metadata'] as String? ?? '{}');
      return decoded is Map ? Map<String, Object?>.from(decoded) : const {};
    } catch (_) {
      return const {};
    }
  }

  bool _matchesAppointmentCategory(Map<String, Object?> record) {
    final metadata = _recordMetadata(record);
    switch (_categoryFilter) {
      case 'appointments':
        return record['category'] == 'appointment';
      case 'doctors':
        return (record['title'] as String? ?? '').trim().isNotEmpty;
      case 'clinics':
        return (metadata['clinic'] as String? ?? '').trim().isNotEmpty;
      case 'reminders':
        return metadata['reminder_enabled'] == true &&
            DateTime.tryParse(metadata['reminder_at'] as String? ?? '') != null;
      default:
        return true;
    }
  }

  String _categoryLabelKey(String category) =>
      widget.feature.key == 'document_vault'
      ? switch (category) {
          'labReport' => 'lockerLabReports',
          'otherDocument' => 'lockerMedicalRecords',
          'imaging' => 'lockerScansDocuments',
          _ => category,
        }
      : category;

  Widget _categoryFilters(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        _CategoryFilter(
          label: S.t(context, 'all'),
          selected: _categoryFilter == null,
          onTap: () => setState(() => _categoryFilter = null),
        ),
        for (final category in widget.feature.categories)
          _CategoryFilter(
            label: S.t(context, _categoryLabelKey(category)),
            selected: _categoryFilter == category,
            onTap: () => setState(() => _categoryFilter = category),
          ),
      ],
    ),
  );

  Widget _appointmentCategoryFilters(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      _CategoryFilter(
        label: S.t(context, 'all'),
        selected: _categoryFilter == null,
        onTap: () => setState(() => _categoryFilter = null),
      ),
      for (final category in _AppointmentManagerSummaryCard._categories)
        _CategoryFilter(
          label: S.t(context, category.label),
          selected: _categoryFilter == category.key,
          onTap: () => setState(() => _categoryFilter = category.key),
        ),
    ],
  );

  Widget _featureCategoryFilters(BuildContext context) =>
      widget.feature.key == 'appointments'
      ? _appointmentCategoryFilters(context)
      : _categoryFilters(context);

  @override
  Widget build(BuildContext context) {
    ref.listen(refreshProvider, (_, _) => _reload());
    ref.listen(selectedMemberProvider, (_, _) => _reload());
    final feature = widget.feature;
    final content = FutureBuilder<List<Map<String, Object?>>>(
      future: _records,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _FriendlyFeatureError(onRetry: _reload);
        if (!snapshot.hasData)
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          );
        final records = snapshot.data!;
        final stepMemberId = ref.watch(selectedMemberProvider) ?? 0;
        final filteredRecords = records.where((record) {
          if (feature.key == 'health_vitals' && _vitalFilter != null) {
            return record['category'] == _vitalFilter;
          }
          if ((feature.key == 'prescription_locker' ||
                  feature.key == 'document_vault') &&
              _categoryFilter != null) {
            return _categoryAliases(_categoryFilter!)
                .contains(record['category']);
          }
          if (feature.key == 'appointments' && _categoryFilter != null) {
            return _matchesAppointmentCategory(record);
          }
          return true;
        }).toList();
        if (feature.key == 'appointments' && _categoryFilter == 'reminders') {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _appointmentCategoryFilters(context),
              const SizedBox(height: 8),
              _AppointmentRemindersView(
                records: filteredRecords,
                onAdd: () => _edit(),
                onView: (record) => _showRecord(context, feature, record),
                onEdit: (record) => _edit(record),
              ),
            ],
          );
        }
        if (records.isEmpty) {
          return Column(
            children: [
              if (_hasCategoryFilters) ...[
                _featureCategoryFilters(context),
                const SizedBox(height: 8),
              ],
              if (feature.key == 'step_counter') ...[
                const _StepPeriodSummary(week: 0, month: 0),
                _StepDailyAchievementChart(memberId: stepMemberId),
                _StepSensorCard(memberId: stepMemberId),
                _StepGoalCard(memberId: stepMemberId, steps: 0),
              ],
              if (feature.key == 'medicine_cabinet')
                _OpenExistingModuleCard(
                  icon: Icons.medication_rounded,
                  title: S.t(context, 'medicines'),
                  subtitle: S.t(context, 'refills'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MedicinesPage()),
                  ),
                ),
              if (feature.key == 'family_calendar')
                _OpenExistingModuleCard(
                  icon: Icons.calendar_month_rounded,
                  title: S.t(context, 'medicationSchedule'),
                  subtitle: S.t(context, 'scheduledDoses'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SchedulePage()),
                  ),
                ),
              _FeatureEmptyState(feature: feature, onAdd: () => _edit()),
            ],
          );
        }
        if (filteredRecords.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hasCategoryFilters) ...[
                _featureCategoryFilters(context),
                const SizedBox(height: 8),
              ],
              EmptyPanel(
                icon: feature.icon,
                title: S.t(context, 'noRecordsForCategory'),
                subtitle: S.t(context, 'tryAnotherRecordCategory'),
              ),
            ],
          );
        }
        final values = filteredRecords.where((r) => r['value'] is num).toList();
        final now = DateTime.now();
        final thisMonth = records.where((row) {
          final at = DateTime.tryParse(row['recorded_at'] as String? ?? '');
          return at != null && at.year == now.year && at.month == now.month;
        });
        final sum = feature.key == 'medical_expenses'
            ? thisMonth.fold<double>(
                0,
                (total, row) =>
                    total + ((row['value'] as num?)?.toDouble() ?? 0),
              )
            : null;
        final stepWeek = now.subtract(Duration(days: now.weekday - 1));
        final stepMonth = DateTime(now.year, now.month);
        final weekSteps = feature.key == 'step_counter'
            ? records
                  .where((row) {
                    final at = DateTime.tryParse(
                      row['recorded_at'] as String? ?? '',
                    );
                    return at != null &&
                        !DateUtils.dateOnly(at)
                            .isBefore(DateUtils.dateOnly(stepWeek));
                  })
                  .fold<int>(
                    0,
                    (total, row) =>
                        total + ((row['value'] as num?)?.toInt() ?? 0),
                  )
            : 0;
        final monthSteps = feature.key == 'step_counter'
            ? records
                  .where((row) {
                    final at = DateTime.tryParse(
                      row['recorded_at'] as String? ?? '',
                    );
                    return at != null &&
                        at.year == stepMonth.year &&
                        at.month == stepMonth.month;
                  })
                  .fold<int>(
                    0,
                    (total, row) =>
                        total + ((row['value'] as num?)?.toInt() ?? 0),
                  )
            : 0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (feature.key == 'health_vitals') ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _CategoryFilter(
                      label: S.t(context, 'all'),
                      selected: _vitalFilter == null,
                      onTap: () => setState(() => _vitalFilter = null),
                    ),
                    for (final key in feature.categories)
                      _CategoryFilter(
                        label: S.t(context, key),
                        selected: _vitalFilter == key,
                        onTap: () => setState(() => _vitalFilter = key),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_hasCategoryFilters) ...[
              _featureCategoryFilters(context),
              const SizedBox(height: 8),
            ],
            if (feature.key == 'step_counter') ...[
              _StepPeriodSummary(week: weekSteps, month: monthSteps),
              _StepDailyAchievementChart(memberId: stepMemberId),
              _StepSensorCard(memberId: stepMemberId),
              _StepGoalCard(
                memberId: stepMemberId,
                steps: records.fold<int>(0, (total, row) {
                  final at = DateTime.tryParse(
                    row['recorded_at'] as String? ?? '',
                  );
                  return at != null && DateUtils.isSameDay(at, DateTime.now())
                      ? total + ((row['value'] as num?)?.toInt() ?? 0)
                      : total;
                }),
              ),
            ],
            if (feature.key == 'medicine_cabinet')
              _OpenExistingModuleCard(
                icon: Icons.medication_rounded,
                title: S.t(context, 'medicines'),
                subtitle: S.t(context, 'refills'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MedicinesPage()),
                ),
              ),
            if (feature.key == 'family_calendar')
              _OpenExistingModuleCard(
                icon: Icons.calendar_month_rounded,
                title: S.t(context, 'medicationSchedule'),
                subtitle: S.t(context, 'scheduledDoses'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SchedulePage()),
                ),
              ),
            if (sum != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: Text(S.t(context, 'totalThisMonth')),
                  trailing: Text(
                    '₹${sum.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            if (values.length >= 2 && feature.key != 'health_vitals' ||
                values.length >= 2 &&
                    feature.key == 'health_vitals' &&
                    _vitalFilter != null)
              _TrendCard(records: values.take(12).toList(), feature: feature),
            if (feature.key == 'emergency_card')
              ...records.map(
                (record) => _EmergencySummaryCard(
                  record: record,
                  onEdit: () => _edit(record),
                ),
              ),
            ...filteredRecords.map(
              (record) => _HealthRecordTile(
                feature: feature,
                record: record,
                onTap: () => _showRecord(context, feature, record),
                onEdit: () => _edit(record),
                onDelete: () => _delete(record),
              ),
            ),
          ],
        );
      },
    );
    if (widget.embedded)
      return Column(
        children: [
          SectionTitle(
            S.t(context, 'recordHistory'),
            action: S.t(context, 'addRecord'),
            onTap: () => _edit(),
          ),
          content,
        ],
      );
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, feature.nameKey)),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: MemberPicker(compact: true),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          S.t(
            context,
            feature.key == 'appointments'
                ? 'appointmentAddAction'
                : 'addRecord',
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 96),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          feature.icon,
                          color: _categoryColor(context, feature.category),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            S.t(context, feature.descriptionKey),
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (feature.key == 'step_counter')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Text(
                      S.t(context, 'manualStepsNote'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (feature.key == 'appointments' ||
                    feature.key == 'family_calendar' ||
                    feature.key == 'vaccinations')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _LocalOnlyNotice(
                      text: S.t(context, 'offlineFeature'),
                    ),
                  ),
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: S.t(context, 'searchRecords'),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _search = value;
                      _records = _load();
                    });
                  },
                ),
                const SizedBox(height: 12),
                content,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureEmptyState extends StatelessWidget {
  const _FeatureEmptyState({required this.feature, required this.onAdd});
  final HealthFeature feature;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _categoryColor(
                context,
                feature.category,
              ).withValues(alpha: .12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              feature.icon,
              color: _categoryColor(context, feature.category),
              size: 32,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            S.t(context, 'noRecordsYet'),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            S.t(context, 'noRecordsHint'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Text(S.t(context, 'addFirstRecord')),
          ),
        ],
      ),
    ),
  );
}

class _LocalOnlyNotice extends StatelessWidget {
  const _LocalOnlyNotice({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer
          .withValues(alpha: .5),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        Icon(
          Icons.offline_bolt_rounded,
          size: 18,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
      ],
    ),
  );
}

class _OpenExistingModuleCard extends StatelessWidget {
  const _OpenExistingModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}

class _StepPeriodSummary extends StatelessWidget {
  const _StepPeriodSummary({required this.week, required this.month});
  final int week;
  final int month;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: _StepTotal(
              label: S.t(context, 'weeklyStepTotal'),
              value: week,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StepTotal(
              label: S.t(context, 'monthlyStepTotal'),
              value: month,
            ),
          ),
        ],
      ),
    ),
  );
}

class _StepDailyAchievementChart extends ConsumerWidget {
  const _StepDailyAchievementChart({required this.memberId});

  final int memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final revision = ref.watch(refreshProvider);
    final db = ref.read(databaseProvider);
    final future = () async {
      final resolvedMemberId = memberId > 0
          ? memberId
          : await db.ensureStarterProfile();
      final records = await db.healthRecords(
        featureKey: 'step_counter',
        memberId: resolvedMemberId,
      );
      final setup = await db.healthFeatureSetup('step_counter');
      final goal =
          (setup['daily_goal_$resolvedMemberId'] as num?)?.toInt() ??
          (setup['daily_goal'] as num?)?.toInt() ??
          6000;
      return (records: records, goal: goal);
    }();

    return FutureBuilder<({List<Map<String, Object?>> records, int goal})>(
      key: ValueKey('step-daily-chart-$revision-$memberId'),
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.show_chart_rounded),
              title: Text(S.t(context, 'stepChartUnavailable')),
              trailing: IconButton(
                tooltip: S.t(context, 'retry'),
                onPressed: () => ref.read(refreshProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          );
        }

        final data = snapshot.data!;
        final today = DateUtils.dateOnly(DateTime.now());
        final firstDay = today.subtract(const Duration(days: 6));
        final days = List.generate(
          7,
          (index) => firstDay.add(Duration(days: index)),
        );
        final dailyCounts = <String, int>{};
        for (final record in data.records) {
          final parsed = DateTime.tryParse(
            record['recorded_at'] as String? ?? '',
          );
          final value = (record['value'] as num?)?.toInt();
          if (parsed == null || value == null || value < 0) continue;
          final localDate = parsed.isUtc ? parsed.toLocal() : parsed;
          final date = DateUtils.dateOnly(localDate);
          if (date.isBefore(firstDay) || date.isAfter(today)) continue;
          final key = DateFormat('yyyy-MM-dd').format(date);
          dailyCounts.update(
            key,
            (count) => count + value,
            ifAbsent: () => value,
          );
        }
        final goal = math.max(1, data.goal);
        final maxSteps = dailyCounts.values.fold<int>(
          goal,
          (highest, count) => math.max(highest, count),
        );
        final scheme = Theme.of(context).colorScheme;
        final locale = Localizations.localeOf(context).toString();
        final compactFormat = NumberFormat.compact(locale: locale);
        const plotHeight = 88.0;
        const valueLabelHeight = 20.0;

        return Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.t(context, 'dailyStepAchievements'),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            S.t(context, 'lastSevenDays'),
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        S
                            .t(context, 'stepGoalSummary')
                            .replaceFirst(
                              '{count}',
                              compactFormat.format(goal),
                            ),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: valueLabelHeight + plotHeight + 20,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final goalFraction = (goal / maxSteps).clamp(0.0, 1.0);
                      final goalLineTop =
                          valueLabelHeight + plotHeight * (1 - goalFraction);
                      final barWidth =
                          (constraints.maxWidth / (days.length * 2.2))
                              .clamp(12.0, 24.0)
                              .toDouble();
                      return Stack(
                        children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            top: goalLineTop,
                            child: Container(
                              height: 1,
                              color: scheme.primary.withValues(alpha: .22),
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final day in days)
                                Expanded(
                                  child: _StepDayBar(
                                    day: day,
                                    today: today,
                                    count:
                                        dailyCounts[DateFormat('yyyy-MM-dd')
                                            .format(day)],
                                    scale: maxSteps,
                                    goal: goal,
                                    barWidth: barWidth,
                                    plotHeight: plotHeight,
                                    compactFormat: compactFormat,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
                if (dailyCounts.isEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    S.t(context, 'noStepEntries'),
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StepDayBar extends StatelessWidget {
  const _StepDayBar({
    required this.day,
    required this.today,
    required this.count,
    required this.scale,
    required this.goal,
    required this.barWidth,
    required this.plotHeight,
    required this.compactFormat,
  });

  final DateTime day;
  final DateTime today;
  final int? count;
  final int scale;
  final int goal;
  final double barWidth;
  final double plotHeight;
  final NumberFormat compactFormat;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isToday = DateUtils.isSameDay(day, today);
    final hasRecord = count != null;
    final steps = count ?? 0;
    final height = hasRecord && steps > 0
        ? (plotHeight * (steps / scale)).clamp(4.0, plotHeight).toDouble()
        : 2.0;
    final color = !hasRecord
        ? scheme.outlineVariant
        : steps >= goal
        ? neonLime
        : scheme.primary.withValues(alpha: .68);
    final dayLabel = localizedDateFormat(context, 'EEE').format(day);
    final exactSteps = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    ).format(steps);

    return Tooltip(
      message: hasRecord
          ? '$dayLabel · $exactSteps ${S.t(context, 'stepCount').toLowerCase()}'
          : '$dayLabel · ${S.t(context, 'noStepEntriesShort')}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          children: [
            SizedBox(
              height: 20,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  hasRecord ? compactFormat.format(steps) : '–',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: plotHeight,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  width: barWidth,
                  height: height,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(7),
                    ),
                    border: isToday
                        ? Border.all(color: scheme.primary, width: 1)
                        : null,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 20,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  dayLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                    color: isToday ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepTotal extends StatelessWidget {
  const _StepTotal({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        '$value ${S.t(context, 'stepCount').toLowerCase()}',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class _StepSensorCard extends ConsumerStatefulWidget {
  const _StepSensorCard({required this.memberId});
  final int memberId;

  @override
  ConsumerState<_StepSensorCard> createState() => _StepSensorCardState();
}

class _StepSensorCardState extends ConsumerState<_StepSensorCard>
    with WidgetsBindingObserver {
  StepSensorStatus? _status;
  StreamSubscription<double>? _subscription;
  Future<void> _pendingSave = Future<void>.value();
  bool _starting = false;
  int _steps = 0;
  int? _memberId;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void didUpdateWidget(covariant _StepSensorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memberId != widget.memberId) {
      _subscription?.cancel();
      StepCounterService.stop();
      _memberId = null;
      _steps = 0;
      _initialize();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _initialize();
  }

  Future<void> _initialize() async {
    try {
      final db = ref.read(databaseProvider);
      _memberId = widget.memberId > 0
          ? widget.memberId
          : await db.ensureStarterProfile();
      final setup = await db.healthFeatureSetup('step_counter');
      if (mounted) {
        setState(() {
          _steps = (setup['sensor_steps_$_memberId'] as num?)?.toInt() ?? 0;
        });
      }
      final status = await StepCounterService.status();
      if (!mounted) return;
      setState(() => _status = status);
      if (status.supported && status.permissionGranted) await _startSensor();
    } catch (_) {
      if (mounted) {
        setState(() {
          _status = const StepSensorStatus(
            supported: false,
            permissionGranted: false,
            permissionPermanentlyDenied: false,
          );
        });
      }
    }
  }

  Future<void> _requestAccess() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final granted = await StepCounterService.requestPermission();
      final status = await StepCounterService.status();
      if (!mounted) return;
      setState(() => _status = status);
      if (granted) await _startSensor();
    } catch (_) {
      if (mounted) setState(() => _error = S.t(context, 'stepSensorError'));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _startSensor() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      await _subscription?.cancel();
      _subscription = StepCounterService.totals.listen(
        (total) {
          _pendingSave = _pendingSave
              .then((_) => _saveSensorTotal(total))
              .catchError((_) {
                if (mounted) {
                  setState(() => _error = S.t(context, 'stepSensorError'));
                }
              });
        },
        onError: (_) {
          if (mounted) setState(() => _error = S.t(context, 'stepSensorError'));
        },
      );
      final started = await StepCounterService.start();
      final status = await StepCounterService.status();
      if (mounted) {
        setState(() {
          _status = status;
          if (!started) _error = S.t(context, 'stepSensorError');
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = S.t(context, 'stepSensorError'));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _saveSensorTotal(double total) async {
    if (!total.isFinite || total < 0 || _memberId == null) return;
    final stepTitle = S.t(context, 'stepCount');
    final db = ref.read(databaseProvider);
    final memberId = _memberId!;
    final setup = await db.healthFeatureSetup('step_counter');
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dayKey = 'sensor_day_$memberId';
    final baselineKey = 'sensor_baseline_$memberId';
    final lastKey = 'sensor_last_$memberId';
    final recordKey = 'sensor_record_id_$memberId';
    final stepsKey = 'sensor_steps_$memberId';
    var baseline = (setup[baselineKey] as num?)?.toDouble();
    var recordId = (setup[recordKey] as num?)?.toInt();
    var stepDay = setup[dayKey] as String?;
    final lastTotal = (setup[lastKey] as num?)?.toDouble();
    var steps = 0;
    if (stepDay != today || baseline == null) {
      stepDay = today;
      baseline = total;
      recordId = null;
    } else if (lastTotal != null && total < lastTotal) {
      // The device rebooted and its cumulative sensor counter restarted.
      baseline = total;
      recordId = null;
    } else {
      steps = math.max(0, (total - baseline).round());
    }
    final savedId = await db.saveHealthRecord(
      id: recordId,
      featureKey: 'step_counter',
      memberId: memberId,
      title: stepTitle,
      category: 'sensor',
      value: steps.toDouble(),
      recordedAt: DateTime.now().toIso8601String(),
      metadata: const {'source': 'android_step_sensor'},
    );
    await db.setHealthFeatureEnabled(
      'step_counter',
      true,
      setup: {
        ...setup,
        dayKey: stepDay,
        baselineKey: baseline,
        lastKey: total,
        recordKey: savedId,
        stepsKey: steps,
      },
    );
    if (mounted && steps != _steps) {
      setState(() => _steps = steps);
      ref.read(refreshProvider.notifier).refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    StepCounterService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final color = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.sensors_rounded, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status == null
                        ? S.t(context, 'checkingStepSensor')
                        : status.supported && status.permissionGranted
                        ? S.t(context, 'stepSensorActive')
                        : status.supported
                        ? S.t(context, 'stepSensorPermission')
                        : S.t(context, 'stepSensorUnavailable'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (status?.supported == true &&
                      status?.permissionGranted == true)
                    Text('$_steps ${S.t(context, 'stepCount').toLowerCase()}'),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            if (_starting || status == null)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (status.supported && !status.permissionGranted)
              TextButton(
                onPressed: status.permissionPermanentlyDenied
                    ? StepCounterService.openAppSettings
                    : _requestAccess,
                child: Text(
                  S.t(
                    context,
                    status.permissionPermanentlyDenied
                        ? 'openAppSettings'
                        : 'grantPermission',
                  ),
                ),
              )
            else if (status.supported && _error != null)
              IconButton(
                onPressed: _startSensor,
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
        ),
      ),
    );
  }
}

class _StepGoalCard extends ConsumerWidget {
  const _StepGoalCard({required this.memberId, required this.steps});
  final int memberId;
  final int steps;
  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
  ) => FutureBuilder<Map<String, Object?>>(
    future: ref.read(databaseProvider).healthFeatureSetup('step_counter'),
    builder: (context, snapshot) {
      final setup = snapshot.data ?? const <String, Object?>{};
      final goal =
          (setup['daily_goal_$memberId'] as num?)?.toInt() ??
          (setup['daily_goal'] as num?)?.toInt() ??
          6000;
      final progress = goal == 0 ? 0.0 : (steps / goal).clamp(0.0, 1.0);
      return Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            final controller = TextEditingController(text: '$goal');
            final value = await showDialog<int>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(S.t(context, 'dailyStepGoal')),
                content: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(S.t(context, 'cancel')),
                  ),
                  FilledButton(
                    onPressed: () {
                      final n = int.tryParse(controller.text.trim());
                      if (n != null && n > 0 && n < 1000000)
                        Navigator.pop(context, n);
                    },
                    child: Text(S.t(context, 'save')),
                  ),
                ],
              ),
            );
            if (value != null) {
              final current = await ref
                  .read(databaseProvider)
                  .healthFeatureSetup('step_counter');
              await ref
                  .read(databaseProvider)
                  .setHealthFeatureEnabled(
                    'step_counter',
                    true,
                    setup: {...current, 'daily_goal_$memberId': value},
                  );
            }
            ref.read(refreshProvider.notifier).refresh();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.flag_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.t(context, 'dailyStepGoal'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '$steps / $goal ${S.t(context, 'stepCount').toLowerCase()}',
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_outlined),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: progress),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _EmergencySummaryCard extends StatelessWidget {
  const _EmergencySummaryCard({required this.record, required this.onEdit});
  final Map<String, Object?> record;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    Map<String, Object?> metadata = const {};
    try {
      metadata = Map<String, Object?>.from(
        jsonDecode(record['metadata'] as String) as Map,
      );
    } catch (_) {}
    final rows = [
      if ((metadata['blood_group'] as String? ?? '').isNotEmpty)
        '${S.t(context, 'bloodGroup')}: ${metadata['blood_group']}',
      if ((metadata['allergies'] as String? ?? '').isNotEmpty)
        '${S.t(context, 'allergies')}: ${metadata['allergies']}',
      if ((metadata['conditions'] as String? ?? '').isNotEmpty)
        '${S.t(context, 'conditions')}: ${metadata['conditions']}',
      if ((metadata['contacts'] as String? ?? '').isNotEmpty)
        '${S.t(context, 'emergencyContacts')}: ${metadata['contacts']}',
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.emergency_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    S.t(context, 'emergencyHealthCard'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            if (rows.isEmpty)
              Text(S.t(context, 'featureNoData'))
            else
              ...rows.map(
                (line) => Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(line),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HealthRecordTile extends StatelessWidget {
  const _HealthRecordTile({
    required this.feature,
    required this.record,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });
  final HealthFeature feature;
  final Map<String, Object?> record;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final category = record['category'] as String? ?? '';
    final value = (record['value'] as num?)?.toDouble();
    final second = (record['secondary_value'] as num?)?.toDouble();
    final date = DateTime.tryParse(record['recorded_at'] as String? ?? '');
    final stamp = date == null
        ? ''
        : localizedDateFormat(context, 'd MMM y · HH:mm').format(date);
    final metadata = _recordMetadata(record);
    String? expiryStatus;
    if (feature.key == 'medicine_cabinet' && date != null) {
      final today = DateUtils.dateOnly(DateTime.now());
      final expiry = DateUtils.dateOnly(date);
      final days = expiry.difference(today).inDays;
      expiryStatus = days < 0
          ? S.t(context, 'expired')
          : days == 0
          ? S.t(context, 'expiresToday')
          : S.t(context, 'expiresInDays').replaceAll('{days}', '$days');
    }
    final unit = _recordUnit(feature.key, category);
    final valueText = value == null
        ? ''
        : feature.key == 'health_vitals' &&
              category == 'bloodPressure' &&
              second != null
        ? '${value.toStringAsFixed(0)}/${second.toStringAsFixed(0)} $unit'
        : '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)} $unit';
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.cardStack),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _categoryColor(
              context,
              feature.category,
            ).withValues(alpha: .12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            feature.icon,
            size: 21,
            color: _categoryColor(context, feature.category),
          ),
        ),
        title: Text(
          (record['title'] as String?)?.isNotEmpty == true
              ? record['title'] as String
              : S.t(context, category.isEmpty ? feature.nameKey : category),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          [
            if (valueText.isNotEmpty) valueText,
            stamp,
            if ((metadata['specialty'] as String? ?? '').isNotEmpty)
              metadata['specialty'] as String,
            if ((metadata['clinic'] as String? ?? '').isNotEmpty)
              metadata['clinic'] as String,
            if (expiryStatus != null) expiryStatus,
            if ((record['note'] as String? ?? '').isNotEmpty)
              record['note'] as String,
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (action) {
            if (action == 'edit') onEdit();
            if (action == 'delete') onDelete();
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(S.t(context, 'edit'))),
            PopupMenuItem(value: 'delete', child: Text(S.t(context, 'delete'))),
          ],
        ),
      ),
    );
  }
}

String _recordUnit(String featureKey, String category) =>
    switch ((featureKey, category)) {
      ('health_vitals', 'bloodPressure') => 'mmHg',
      ('health_vitals', 'bloodSugar') => 'mg/dL',
      ('health_vitals', 'heartRate') => 'bpm',
      ('health_vitals', 'bodyTemperature') => '°C',
      ('health_vitals', 'oxygenLevel') => '%',
      ('health_vitals', 'weight') || ('weight_bmi', _) => 'kg',
      ('step_counter', _) => 'steps',
      ('sleep_tracker', _) => 'h',
      ('medical_expenses', _) => '₹',
      _ => '',
    };

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.records, required this.feature});
  final List<Map<String, Object?>> records;
  final HealthFeature feature;
  @override
  Widget build(BuildContext context) {
    final sorted = records.reversed.take(10).toList();
    final values = sorted.map((r) => (r['value'] as num).toDouble()).toList();
    final color = _categoryColor(context, feature.category);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    S.t(context, 'recordHistory'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${values.last.toStringAsFixed(1)} ${_recordUnit(feature.key, sorted.last['category'] as String? ?? '')}',
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 92,
              width: double.infinity,
              child: CustomPaint(
                painter: _TrendPainter(
                  values: values,
                  color: color,
                  grid: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            Text(
              '${sorted.length} ${S.t(context, 'records')}',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.values,
    required this.color,
    required this.grid,
  });
  final List<double> values;
  final Color color;
  final Color grid;
  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    for (var y = 1; y < 4; y++)
      canvas.drawLine(
        Offset(0, size.height * y / 4),
        Offset(size.width, size.height * y / 4),
        Paint()
          ..color = grid.withValues(alpha: .35)
          ..strokeWidth = 1,
      );
    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    if (high == low) {
      low -= 1;
      high += 1;
    }
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y =
          size.height -
          ((values[i] - low) / (high - low)) * (size.height - 12) -
          6;
      points.add(Offset(x, y));
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) path.lineTo(point.dx, point.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final point in points)
      canvas.drawCircle(point, 3.2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

Future<void> _showRecord(
  BuildContext context,
  HealthFeature feature,
  Map<String, Object?> record,
) async {
  final path = record['attachment_path'] as String?;
  Map<String, Object?> meta = const {};
  try {
    meta = Map<String, Object?>.from(
      jsonDecode(record['metadata'] as String) as Map,
    );
  } catch (_) {}
  final isEmergency = feature.key == 'emergency_card';
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                S.t(context, 'viewDetails'),
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text(record['title'] as String? ?? ''),
              if ((record['category'] as String? ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${S.t(context, 'category')}: ${S.t(context, record['category'] as String)}',
                  ),
                ),
              if ((record['note'] as String? ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(record['note'] as String),
                ),
              if (isEmergency) ...[
                for (final item in [
                  ('blood_group', 'bloodGroup'),
                  ('allergies', 'allergies'),
                  ('conditions', 'conditions'),
                  ('contacts', 'emergencyContacts'),
                  ('medicines', 'currentMedicines'),
                ])
                  if ((meta[item.$1] as String? ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${S.t(context, item.$2)}: ${meta[item.$1]}'),
                    ),
              ],
              if (path != null) ...[
                const SizedBox(height: 14),
                if (!File(path).existsSync())
                  Text(S.t(context, 'attachmentNotFound'))
                else if (_looksLikeImage(path))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      height: 260,
                    ),
                  )
                else
                  Row(
                    children: [
                      const Icon(Icons.picture_as_pdf_rounded),
                      const SizedBox(width: 8),
                      Expanded(child: Text(p.basename(path))),
                    ],
                  ),
                if (File(path).existsSync())
                  OutlinedButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(files: [XFile(path)]),
                    ),
                    icon: const Icon(Icons.share_outlined),
                    label: Text(S.t(context, 'shareFile')),
                  ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

Map<String, Object?> _recordMetadata(Map<String, Object?> record) {
  try {
    final decoded = jsonDecode(record['metadata'] as String? ?? '{}');
    return decoded is Map ? Map<String, Object?>.from(decoded) : const {};
  } catch (_) {
    return const {};
  }
}

bool _looksLikeImage(String path) => const {
  '.png',
  '.jpg',
  '.jpeg',
  '.webp',
  '.heic',
}.contains(p.extension(path).toLowerCase());

class HealthRecordEditorPage extends ConsumerStatefulWidget {
  const HealthRecordEditorPage({
    super.key,
    required this.feature,
    required this.memberId,
    this.record,
  });
  final HealthFeature feature;
  final int memberId;
  final Map<String, Object?>? record;
  @override
  ConsumerState<HealthRecordEditorPage> createState() =>
      _HealthRecordEditorPageState();
}

class _HealthRecordEditorPageState
    extends ConsumerState<HealthRecordEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _categoryText;
  late final TextEditingController _clinic;
  late final TextEditingController _notes;
  late final TextEditingController _value;
  late final TextEditingController _secondary;
  late final TextEditingController _bloodGroup;
  late final TextEditingController _allergies;
  late final TextEditingController _conditions;
  late final TextEditingController _contacts;
  late final TextEditingController _medicines;
  bool _allergiesNoneKnown = false;
  bool _conditionsNoneKnown = false;
  bool _medicinesNoneKnown = false;
  late DateTime _recordedAt;
  DateTime? _nextDoseDate;
  TimeOfDay _bedtime = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _wakeTime = const TimeOfDay(hour: 7, minute: 0);
  String? _category;
  String? _attachmentPath;
  bool _reminder = false;
  int _appointmentReminderLeadMinutes = 0;
  DateTime? _customAppointmentReminderAt;
  bool _busy = false;
  String? _error;

  HealthFeature get feature => widget.feature;
  bool get _isVitals => feature.key == 'health_vitals';
  bool get _isEmergency => feature.key == 'emergency_card';
  bool get _isSleep => feature.key == 'sleep_tracker';
  bool get _isNumeric => const {
    'health_vitals',
    'weight_bmi',
    'step_counter',
    'medical_expenses',
  }.contains(feature.key);
  bool get _hasTimedEvent =>
      const {'appointments', 'family_calendar'}.contains(feature.key);
  bool get _canRemind => _hasTimedEvent || feature.key == 'vaccinations';
  bool get _needsAttachment =>
      const {'prescription_locker', 'document_vault'}.contains(feature.key);
  bool get _hasCategoryDropdown =>
      feature.categories.isNotEmpty && feature.key != 'appointments';

  Widget _noneKnownChip({
    required String label,
    required bool selected,
    required TextEditingController controller,
    required ValueChanged<bool> onSelected,
  }) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: FilterChip(
      selected: selected,
      label: Text(label),
      onSelected: (value) {
        setState(() => onSelected(value));
        if (value) controller.clear();
      },
    ),
  );

  @override
  void initState() {
    super.initState();
    final row = widget.record;
    Map<String, Object?> metadata = const {};
    try {
      metadata = Map<String, Object?>.from(
        jsonDecode(row?['metadata'] as String? ?? '{}') as Map,
      );
    } catch (_) {}
    _title = TextEditingController(text: row?['title'] as String? ?? '');
    _categoryText = TextEditingController(
      text: metadata['specialty'] as String? ?? '',
    );
    _clinic = TextEditingController(text: metadata['clinic'] as String? ?? '');
    _notes = TextEditingController(text: row?['note'] as String? ?? '');
    _value = TextEditingController(
      text: row?['value'] == null ? '' : '${row!['value']}',
    );
    _secondary = TextEditingController(
      text: row?['secondary_value'] == null ? '' : '${row!['secondary_value']}',
    );
    _bloodGroup = TextEditingController(
      text: metadata['blood_group'] as String? ?? '',
    );
    _allergies = TextEditingController(
      text: metadata['allergies'] as String? ?? '',
    );
    _conditions = TextEditingController(
      text: metadata['conditions'] as String? ?? '',
    );
    _contacts = TextEditingController(
      text: metadata['contacts'] as String? ?? '',
    );
    _medicines = TextEditingController(
      text: metadata['medicines'] as String? ?? '',
    );
    _allergiesNoneKnown = metadata['allergies_none_known'] == true;
    _conditionsNoneKnown = metadata['conditions_none_known'] == true;
    _medicinesNoneKnown = metadata['medicines_none_known'] == true;
    _recordedAt =
        DateTime.tryParse(row?['recorded_at'] as String? ?? '') ??
        DateTime.now();
    _nextDoseDate = DateTime.tryParse(
      metadata['next_dose_at'] as String? ?? '',
    );
    final savedCategory = row?['category'] as String?;
    _category =
        feature.key == 'prescription_locker' && savedCategory == 'prescription'
        ? 'prescriptions'
        : (savedCategory?.isNotEmpty == true
              ? savedCategory
              : (feature.categories.isEmpty ? null : feature.categories.first));
    _attachmentPath = row?['attachment_path'] as String?;
    _reminder = metadata['reminder_enabled'] == true;
    _appointmentReminderLeadMinutes =
        (metadata['reminder_lead_minutes'] as num?)?.toInt() ?? 0;
    if (_appointmentReminderLeadMinutes == -1) {
      _customAppointmentReminderAt = DateTime.tryParse(
        metadata['reminder_at'] as String? ?? '',
      );
    }
    final bed = int.tryParse('${metadata['bedtime_minutes'] ?? ''}');
    final wake = int.tryParse('${metadata['wake_minutes'] ?? ''}');
    if (bed != null)
      _bedtime = TimeOfDay(hour: (bed ~/ 60) % 24, minute: bed % 60);
    if (wake != null)
      _wakeTime = TimeOfDay(hour: (wake ~/ 60) % 24, minute: wake % 60);
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _categoryText,
      _clinic,
      _notes,
      _value,
      _secondary,
      _bloodGroup,
      _allergies,
      _conditions,
      _contacts,
      _medicines,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? S.t(context, 'requiredField') : null;
  String? _positive(String? raw, {bool whole = false}) {
    final number = double.tryParse((raw ?? '').trim().replaceAll(',', '.'));
    if (number == null ||
        !number.isFinite ||
        number <= 0 ||
        (whole && number != number.roundToDouble()))
      return S.t(context, 'invalidNumber');
    if (feature.key == 'step_counter' && number > 1000000)
      return S.t(context, 'invalidNumber');
    if (feature.key == 'medical_expenses' && number > 100000000)
      return S.t(context, 'invalidNumber');
    if (feature.key == 'weight_bmi' && number > 500)
      return S.t(context, 'invalidNumber');
    if (_isVitals) {
      final plausible = switch (_category) {
        'bloodPressure' => number >= 30 && number <= 300,
        'bloodSugar' => number >= 10 && number <= 2000,
        'heartRate' => number >= 20 && number <= 300,
        'bodyTemperature' => number >= 25 && number <= 45,
        'oxygenLevel' => number >= 50 && number <= 100,
        'weight' => number >= 1 && number <= 500,
        _ => true,
      };
      if (!plausible) return S.t(context, 'invalidNumber');
    }
    return null;
  }

  String? _positiveBloodPressureDiastolic(String? raw) {
    final number = double.tryParse((raw ?? '').trim().replaceAll(',', '.'));
    if (number == null || !number.isFinite || number < 20 || number > 200) {
      return S.t(context, 'invalidNumber');
    }
    return null;
  }

  Future<void> _pickDate({bool nextDose = false}) async {
    final initial = nextDose ? (_nextDoseDate ?? _recordedAt) : _recordedAt;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      helpText: S.t(context, 'recordDate'),
    );
    if (picked == null) return;
    setState(() {
      if (nextDose)
        _nextDoseDate = DateTime(picked.year, picked.month, picked.day);
      else
        _recordedAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _recordedAt.hour,
          _recordedAt.minute,
        );
      _error = null;
    });
  }

  Future<void> _pickEventTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_recordedAt),
    );
    if (picked != null)
      setState(
        () => _recordedAt = DateTime(
          _recordedAt.year,
          _recordedAt.month,
          _recordedAt.day,
          picked.hour,
          picked.minute,
        ),
      );
  }

  Future<void> _pickCustomAppointmentReminder() async {
    final current = _customAppointmentReminderAt ?? _recordedAt;
    final date = await showDatePicker(
      context: context,
      initialDate: DateUtils.dateOnly(current),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      helpText: S.t(context, 'appointmentReminderTime'),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    setState(() {
      _customAppointmentReminderAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _error = null;
    });
  }

  Future<void> _pickSleepTime(bool bedtime) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: bedtime ? _bedtime : _wakeTime,
    );
    if (picked != null)
      setState(() {
        if (bedtime)
          _bedtime = picked;
        else
          _wakeTime = picked;
      });
  }

  String _timeText(TimeOfDay value) => value.format(context);

  Future<void> _attachFile() async {
    try {
      final source = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(S.t(context, 'takePhoto')),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(S.t(context, 'choosePhoto')),
                onTap: () => Navigator.pop(context, 'image'),
              ),
              ListTile(
                leading: const Icon(Icons.attach_file_rounded),
                title: Text(S.t(context, 'attachFile')),
                onTap: () => Navigator.pop(context, 'file'),
              ),
            ],
          ),
        ),
      );
      if (source == null) return;
      String? path;
      if (source == 'camera' || source == 'image') {
        final picked = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 85,
          maxWidth: 1800,
        );
        if (picked != null) path = await persistImage(picked.path);
      } else {
        final result = await FilePicker.pickFiles(type: FileType.any);
        final pickedPath = result.isEmpty ? null : result.first.path;
        if (pickedPath != null && await File(pickedPath).exists()) {
          final dir = await getApplicationDocumentsDirectory();
          final media = Directory(p.join(dir.path, 'app_media'))
            ..createSync(recursive: true);
          final target = File(
            p.join(
              media.path,
              '${DateTime.now().microsecondsSinceEpoch}-${p.basename(pickedPath)}',
            ),
          );
          path = (await File(pickedPath).copy(target.path)).path;
        }
      }
      if (path != null && mounted)
        setState(() {
          _attachmentPath = path;
          _error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() => _error = S.t(context, 'attachmentUnavailable'));
    }
  }

  Future<void> _save() async {
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
    final labels = <String, String>{
      for (final key in {
        ...feature.categories,
        'weight',
        'stepCount',
        'sleepTracker',
        'emergencyHealthCard',
        'reminderPermissionDenied',
        'openAppSettings',
        'errorLoadingRecords',
      })
        key: S.t(context, key),
    };
    if (_canRemind &&
        _reminder &&
        feature.key == 'vaccinations' &&
        _nextDoseDate == null) {
      setState(() => _error = S.t(context, 'invalidRecordDate'));
      return;
    }
    if (feature.key == 'appointments' &&
        _reminder &&
        _appointmentReminderLeadMinutes == -1) {
      final customAt = _customAppointmentReminderAt;
      if (customAt == null) {
        setState(
          () => _error = S.t(context, 'appointmentReminderTimeRequired'),
        );
        return;
      }
      if (!customAt.isBefore(_recordedAt)) {
        setState(() => _error = S.t(context, 'appointmentReminderBeforeVisit'));
        return;
      }
    }
    var reminderGranted = true;
    if (_canRemind && _reminder) {
      try {
        final service = ref.read(notificationServiceProvider);
        reminderGranted = await service.notificationsEnabled();
        if (!reminderGranted)
          reminderGranted = (await service.requestPermissions()).notifications;
      } catch (_) {
        reminderGranted = false;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final category = _isVitals
          ? (_category ?? feature.categories.first)
          : feature.key == 'appointments'
          ? 'appointment'
          : (_category ?? _categoryText.text.trim());
      final metadata = <String, Object?>{
        'reminder_enabled': _canRemind && _reminder,
      };
      if (feature.key == 'appointments') {
        metadata['specialty'] = _categoryText.text.trim();
        metadata['clinic'] = _clinic.text.trim();
      }
      double? value;
      double? secondary;
      String title = _title.text.trim();
      String note = _notes.text.trim();
      if (_isVitals) {
        title = labels[category] ?? category;
        value = double.parse(_value.text.trim().replaceAll(',', '.'));
        if (category == 'bloodPressure')
          secondary = double.parse(_secondary.text.trim().replaceAll(',', '.'));
      } else if (feature.key == 'weight_bmi') {
        title = labels['weight']!;
        value = double.parse(_value.text.trim().replaceAll(',', '.'));
      } else if (feature.key == 'step_counter') {
        title = labels['stepCount']!;
        value = double.parse(_value.text.trim());
      } else if (feature.key == 'medical_expenses') {
        title = labels[category] ?? category;
        value = double.parse(_value.text.trim().replaceAll(',', '.'));
      } else if (_isSleep) {
        title = labels['sleepTracker']!;
        final bed = _bedtime.hour * 60 + _bedtime.minute;
        final wake = _wakeTime.hour * 60 + _wakeTime.minute;
        var minutes = wake - bed;
        if (minutes <= 0) minutes += 24 * 60;
        value = minutes / 60;
        metadata['bedtime_minutes'] = bed;
        metadata['wake_minutes'] = wake;
      } else if (_isEmergency) {
        title = labels['emergencyHealthCard']!;
        metadata.addAll({
          'blood_group': _bloodGroup.text.trim(),
          'allergies': _allergies.text.trim(),
          'allergies_none_known':
              _allergiesNoneKnown && _allergies.text.trim().isEmpty,
          'conditions': _conditions.text.trim(),
          'conditions_none_known':
              _conditionsNoneKnown && _conditions.text.trim().isEmpty,
          'contacts': _contacts.text.trim(),
          'medicines': _medicines.text.trim(),
          'medicines_none_known':
              _medicinesNoneKnown && _medicines.text.trim().isEmpty,
        });
      }
      if (feature.key == 'vaccinations' && _nextDoseDate != null) {
        metadata['next_dose_at'] = _nextDoseDate!.toIso8601String();
        if (_reminder)
          metadata['reminder_at'] = DateTime(
            _nextDoseDate!.year,
            _nextDoseDate!.month,
            _nextDoseDate!.day,
            9,
          ).toIso8601String();
      }
      if (_canRemind && _reminder && feature.key != 'vaccinations') {
        if (feature.key == 'appointments') {
          final reminderAt = _appointmentReminderLeadMinutes == -1
              ? _customAppointmentReminderAt!
              : _recordedAt.subtract(
                  Duration(minutes: _appointmentReminderLeadMinutes),
                );
          metadata['reminder_at'] = reminderAt.toIso8601String();
          metadata['reminder_lead_minutes'] = _appointmentReminderLeadMinutes;
        } else {
          metadata['reminder_at'] = _recordedAt.toIso8601String();
        }
      }
      final db = ref.read(databaseProvider);
      await db.saveHealthRecord(
        id: widget.record?['id'] as int?,
        featureKey: feature.key,
        memberId: widget.memberId,
        title: title,
        category: category,
        note: note,
        value: value,
        secondaryValue: secondary,
        recordedAt: _recordedAt.toIso8601String(),
        attachmentPath: _attachmentPath,
        metadata: metadata,
      );
      if (feature.key == 'weight_bmi' && value != null)
        await _updateCurrentBmi(db, value);
      if (_canRemind)
        await ref.read(notificationServiceProvider).rebuildSchedules();
      if (mounted) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.pop(context, true);
        if (_canRemind && _reminder && !reminderGranted) {
          messenger?.showSnackBar(
            SnackBar(
              content: Text(labels['reminderPermissionDenied']!),
              action: SnackBarAction(
                label: labels['openAppSettings']!,
                onPressed: StepCounterService.openAppSettings,
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted)
        setState(() {
          _error = labels['errorLoadingRecords'];
          _busy = false;
        });
    }
  }

  Future<void> _updateCurrentBmi(AppDatabase db, double weightKg) async {
    final current = await db.bmiMeasurement(widget.memberId);
    if (current == null) return;
    final height = (current['height_cm'] as num).toDouble();
    final birth = DateTime.tryParse(current['birth_date'] as String? ?? '');
    if (birth == null ||
        !height.isFinite ||
        !weightKg.isFinite ||
        weightKg <= 0)
      return;
    final result = await BmiCalculator.calculate(
      heightCm: height,
      weightKg: weightKg,
      birthDate: birth,
      measuredAt: DateTime.now(),
      sex: current['reference_sex'] as String?,
    );
    await db.saveBmiMeasurement(
      memberId: widget.memberId,
      heightCm: height,
      weightKg: weightKg,
      bmi: result.bmi,
      birthDate: DateFormat('yyyy-MM-dd').format(birth),
      ageMonths: result.ageMonths,
      referenceSex: result.requiresSex
          ? current['reference_sex'] as String?
          : null,
    );
  }

  Widget _numberInput({
    required String label,
    required TextEditingController controller,
    String? unit,
    bool whole = false,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: !whole),
    decoration: InputDecoration(labelText: label, suffixText: unit),
    validator: validator ?? (value) => _positive(value, whole: whole),
  );

  Widget _dateTile({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
    String? subtitle,
  }) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
      leading: const Icon(Icons.calendar_today_outlined),
      title: Text(label),
      subtitle: Text(
        subtitle ?? localizedDateFormat(context, 'd MMM y').format(date),
      ),
      trailing: const Icon(Icons.edit_calendar_outlined),
      onTap: onTap,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final feature = widget.feature;
    final existing = widget.record != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          S.t(
            context,
            feature.key == 'appointments'
                ? existing
                      ? 'appointmentEditAction'
                      : 'appointmentAddAction'
                : existing
                ? 'editRecord'
                : 'addRecord',
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: Text(S.t(context, 'save')),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                children: [
                  Text(
                    S.t(context, feature.nameKey),
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    S.t(context, 'childrenScreeningDisclaimer'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_hasCategoryDropdown)
                    DropdownButtonFormField<String>(
                      key: ValueKey(_category),
                      initialValue: _category,
                      decoration: InputDecoration(
                        labelText: S.t(
                          context,
                          _isVitals ? 'recordMetric' : 'category',
                        ),
                      ),
                      items: feature.categories
                          .map(
                            (key) => DropdownMenuItem(
                              value: key,
                              child: Text(S.t(context, key)),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setState(() {
                        _category = value;
                        _error = null;
                      }),
                    ),
                  if (feature.key == 'appointments') ...[
                    TextFormField(
                      controller: _categoryText,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'specialty'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _clinic,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'clinic'),
                      ),
                    ),
                  ],
                  if (!_isVitals &&
                      !_isEmergency &&
                      !_isSleep &&
                      !const {
                        'weight_bmi',
                        'step_counter',
                        'medical_expenses',
                      }.contains(feature.key)) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _title,
                      decoration: InputDecoration(
                        labelText: S.t(
                          context,
                          feature.key == 'vaccinations'
                              ? 'vaccineName'
                              : feature.key == 'appointments'
                              ? 'doctor'
                              : 'recordTitle',
                        ),
                      ),
                      validator: _required,
                    ),
                  ],
                  if (_isEmergency) ...[
                    Text(
                      S.t(context, 'emergencyNoneKnownHint'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _bloodGroup,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'bloodGroup'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _allergies,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'allergies'),
                      ),
                      onChanged: (value) {
                        if (value.trim().isNotEmpty && _allergiesNoneKnown) {
                          setState(() => _allergiesNoneKnown = false);
                        }
                      },
                    ),
                    _noneKnownChip(
                      label: S.t(context, 'noKnownAllergies'),
                      selected: _allergiesNoneKnown,
                      controller: _allergies,
                      onSelected: (value) => _allergiesNoneKnown = value,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _conditions,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'conditions'),
                      ),
                      onChanged: (value) {
                        if (value.trim().isNotEmpty && _conditionsNoneKnown) {
                          setState(() => _conditionsNoneKnown = false);
                        }
                      },
                    ),
                    _noneKnownChip(
                      label: S.t(context, 'noKnownConditions'),
                      selected: _conditionsNoneKnown,
                      controller: _conditions,
                      onSelected: (value) => _conditionsNoneKnown = value,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _contacts,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'emergencyContacts'),
                        helperText: S.t(context, 'emergencyContactFormatHint'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _medicines,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'currentMedicines'),
                      ),
                      onChanged: (value) {
                        if (value.trim().isNotEmpty && _medicinesNoneKnown) {
                          setState(() => _medicinesNoneKnown = false);
                        }
                      },
                    ),
                    _noneKnownChip(
                      label: S.t(context, 'noCurrentMedicines'),
                      selected: _medicinesNoneKnown,
                      controller: _medicines,
                      onSelected: (value) => _medicinesNoneKnown = value,
                    ),
                  ],
                  if (_isNumeric) ...[
                    const SizedBox(height: 12),
                    _numberInput(
                      label: _isVitals
                          ? _vitalValueLabel(context, _category)
                          : S.t(
                              context,
                              feature.key == 'step_counter'
                                  ? 'stepCount'
                                  : feature.key == 'medical_expenses'
                                  ? 'amountRupees'
                                  : 'weight',
                            ),
                      controller: _value,
                      unit: _isVitals
                          ? _vitalUnit(_category)
                          : feature.key == 'step_counter'
                          ? null
                          : feature.key == 'medical_expenses'
                          ? '₹'
                          : 'kg',
                      whole: feature.key == 'step_counter',
                    ),
                    if (_isVitals && _category == 'bloodPressure') ...[
                      const SizedBox(height: 12),
                      _numberInput(
                        label: S.t(context, 'recordSecondaryValue'),
                        controller: _secondary,
                        unit: 'mmHg',
                        validator: _positiveBloodPressureDiastolic,
                      ),
                    ],
                  ],
                  if (_isSleep) ...[
                    const SizedBox(height: 10),
                    _dateTile(
                      label: S.t(context, 'recordDate'),
                      date: _recordedAt,
                      onTap: () => _pickDate(),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _timeButton(
                            S.t(context, 'sleepBedtime'),
                            _timeText(_bedtime),
                            () => _pickSleepTime(true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _timeButton(
                            S.t(context, 'sleepWakeTime'),
                            _timeText(_wakeTime),
                            () => _pickSleepTime(false),
                          ),
                        ),
                      ],
                    ),
                  ] else
                    _dateTile(
                      label: S.t(
                        context,
                        feature.key == 'medicine_cabinet'
                            ? 'medicineExpiryDate'
                            : 'recordDate',
                      ),
                      date: _recordedAt,
                      onTap: () => _pickDate(),
                      subtitle: localizedDateFormat(
                        context,
                        _hasTimedEvent ? 'd MMM y' : 'd MMM y',
                      ).format(_recordedAt),
                    ),
                  if (_hasTimedEvent)
                    _timeButton(
                      S.t(context, 'recordTime'),
                      _timeText(TimeOfDay.fromDateTime(_recordedAt)),
                      _pickEventTime,
                    ),
                  if (feature.key == 'vaccinations')
                    _dateTile(
                      label: S.t(context, 'nextDoseDate'),
                      date: _nextDoseDate ?? _recordedAt,
                      subtitle: _nextDoseDate == null
                          ? S.t(context, 'notSet')
                          : localizedDateFormat(
                              context,
                              'd MMM y',
                            ).format(_nextDoseDate!),
                      onTap: () => _pickDate(nextDose: true),
                    ),
                  if (_canRemind) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        S.t(
                          context,
                          feature.key == 'appointments'
                              ? 'appointmentSetReminder'
                              : 'remindAtEvent',
                        ),
                      ),
                      subtitle: feature.key == 'appointments'
                          ? Text(S.t(context, 'appointmentLocalReminderHint'))
                          : null,
                      value: _reminder,
                      onChanged: (value) => setState(() => _reminder = value),
                    ),
                    if (feature.key == 'appointments' && _reminder) ...[
                      const SizedBox(height: 4),
                      DropdownButtonFormField<int>(
                        initialValue: _appointmentReminderLeadMinutes,
                        decoration: InputDecoration(
                          labelText: S.t(context, 'appointmentReminderTiming'),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 0,
                            child: Text(
                              S.t(context, 'appointmentReminderAtVisit'),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 10,
                            child: Text(
                              S.t(context, 'appointmentReminderTenMinutes'),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 60,
                            child: Text(
                              S.t(context, 'appointmentReminderOneHour'),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 1440,
                            child: Text(
                              S.t(context, 'appointmentReminderOneDay'),
                            ),
                          ),
                          DropdownMenuItem(
                            value: -1,
                            child: Text(
                              S.t(context, 'appointmentReminderCustom'),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _appointmentReminderLeadMinutes = value;
                            _error = null;
                          });
                        },
                      ),
                      if (_appointmentReminderLeadMinutes == -1) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : _pickCustomAppointmentReminder,
                          icon: const Icon(Icons.schedule_rounded),
                          label: Text(
                            _customAppointmentReminderAt == null
                                ? S.t(context, 'appointmentChooseCustomTime')
                                : localizedDateFormat(
                                    context,
                                    'd MMM y · HH:mm',
                                  ).format(_customAppointmentReminderAt!),
                          ),
                        ),
                      ],
                    ],
                  ],
                  if (_needsAttachment) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _attachFile,
                      icon: const Icon(Icons.attach_file_rounded),
                      label: Text(
                        S.t(
                          context,
                          _attachmentPath == null ? 'attachFile' : 'changeFile',
                        ),
                      ),
                    ),
                    if (_attachmentPath != null)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.basename(_attachmentPath!),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => _attachmentPath = null),
                            tooltip: S.t(context, 'removeFile'),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    if (_attachmentPath != null &&
                        _looksLikeImage(_attachmentPath!) &&
                        File(_attachmentPath!).existsSync())
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Image.file(
                            File(_attachmentPath!),
                            height: 180,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                  ],
                  if (!_isEmergency) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notes,
                      minLines: 2,
                      maxLines: 5,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'recordNotes'),
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                  if (feature.key == 'step_counter')
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        S.t(context, 'manualStepsNote'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _InfoNote(text: _error!),
                    ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _busy ? S.t(context, 'saving') : S.t(context, 'save'),
                    ),
                  ),
                  if (existing &&
                      widget.record?['attachment_path'] != _attachmentPath)
                    const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _timeButton(String label, String value, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Card(
      child: ListTile(
        leading: const Icon(Icons.schedule_rounded),
        title: Text(label),
        trailing: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        onTap: onTap,
      ),
    ),
  );
}

String _vitalValueLabel(BuildContext context, String? category) =>
    switch (category) {
      'bloodPressure' => S.t(context, 'recordValue'),
      'bloodSugar' => S.t(context, 'bloodSugar'),
      'heartRate' => S.t(context, 'heartRate'),
      'bodyTemperature' => S.t(context, 'bodyTemperature'),
      'oxygenLevel' => S.t(context, 'oxygenLevel'),
      'weight' => S.t(context, 'weight'),
      _ => S.t(context, 'recordValue'),
    };

String? _vitalUnit(String? category) => switch (category) {
  'bloodPressure' => 'mmHg',
  'bloodSugar' => 'mg/dL',
  'heartRate' => 'bpm',
  'bodyTemperature' => '°C',
  'oxygenLevel' => '%',
  'weight' => 'kg',
  _ => null,
};

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: .5),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
    ),
  );
}
