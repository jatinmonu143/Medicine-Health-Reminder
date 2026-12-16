import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../state/providers.dart';
import '../shared.dart';

class MedicinesPage extends ConsumerWidget {
  const MedicinesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medicines = ref.watch(medicinesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, 'medicines')),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 18),
            child: MemberPicker(compact: true),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MedicineFormPage()),
        ).then((_) => ref.read(refreshProvider.notifier).refresh()),
        icon: const Icon(Icons.add),
        label: Text(S.t(context, 'addMedicine')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: medicines.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  Center(child: Text('Could not load medicines: $e')),
              data: (items) {
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: EmptyPanel(
                        icon: Icons.medication_outlined,
                        title: S.t(context, 'medicineListEmpty'),
                        subtitle: S.t(context, 'addPrescribedSchedule'),
                        action: S.t(context, 'addMedicine'),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MedicineFormPage(),
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${items.length} active ${items.length == 1 ? 'medicine' : 'medicines'}',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RefillManagementPage(),
                            ),
                          ),
                          icon: const Icon(Icons.inventory_2_outlined),
                          tooltip: S.t(context, 'refills'),
                        ),
                      ],
                    ),
                    ...items.map(
                      (medicine) => Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.cardStack,
                        ),
                        child: _MedicineCard(medicine: medicine),
                      ),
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

class _MedicineCard extends ConsumerWidget {
  const _MedicineCard({required this.medicine});
  final Map<String, Object?> medicine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = (medicine['current_quantity'] as num?)?.toDouble() ?? 0;
    final threshold = (medicine['refill_threshold'] as num?)?.toDouble() ?? 0;
    final paused = medicine['paused'] == 1;
    final trackingEnabled = (medicine['tracking_enabled'] as int? ?? 1) == 1;
    final low = trackingEnabled && stock <= threshold;
    final expiryDate = DateTime.tryParse(
      medicine['expiry_date'] as String? ?? '',
    );
    final photo = medicine['photo_path'] as String?;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _showActions(context, ref),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: isLight
                      ? scheme.primaryContainer
                      : neonMint.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: photo != null && File(photo).existsSync()
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.file(File(photo), fit: BoxFit.cover),
                      )
                    : Icon(
                        Icons.medication_outlined,
                        color: isLight ? brand : neonMint,
                        size: 28,
                      ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            medicine['name'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (paused) const StatusBadge('skipped'),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${medicine['type']}  ·  ${medicine['strength']}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      trackingEnabled
                          ? '${medicine['member_name']}  ·  stock ${stock.toStringAsFixed(stock == stock.roundToDouble() ? 0 : 1)} ${medicine['stock_unit']}'
                          : '${medicine['member_name']}  ·  ${S.t(context, 'stockTrackingOff')}',
                      style: TextStyle(
                        color: low
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: low ? FontWeight.w700 : FontWeight.normal,
                      ),
                    ),
                    if (trackingEnabled && expiryDate != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${S.t(context, 'medicineExpiryDate')}  ·  ${localizedDateFormat(context, 'd MMM yyyy').format(expiryDate)}',
                        style: TextStyle(
                          color:
                              DateUtils.dateOnly(expiryDate)
                                  .isBefore(DateUtils.dateOnly(DateTime.now()))
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _showActions(context, ref),
                icon: const Icon(Icons.more_vert),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showActions(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                medicine['name'] as String,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${medicine['strength']} · ${medicine['member_name']}',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(S.t(context, 'edit')),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: Icon(
                medicine['paused'] == 1
                    ? Icons.play_arrow_rounded
                    : Icons.pause_rounded,
              ),
              title: Text(
                medicine['paused'] == 1
                    ? S.t(context, 'resumeSchedule')
                    : S.t(context, 'pauseSchedule'),
              ),
              onTap: () => Navigator.pop(context, 'pause'),
            ),
            if ((medicine['tracking_enabled'] as int? ?? 1) == 1)
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(S.t(context, 'recordRefill')),
                onTap: () => Navigator.pop(context, 'refill'),
              ),
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: Text(S.t(context, 'archiveMedicine')),
              onTap: () => Navigator.pop(context, 'archive'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(S.t(context, 'deleteMedicinePermanently')),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (result == 'edit' && context.mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MedicineFormPage(medicineId: medicine['id'] as int),
        ),
      );
      ref.read(refreshProvider.notifier).refresh();
    } else if (result == 'pause') {
      await ref
          .read(databaseProvider)
          .setMedicinePaused(medicine['id'] as int, medicine['paused'] != 1);
      await ref.read(notificationServiceProvider).rebuildSchedules();
      ref.read(refreshProvider.notifier).refresh();
    } else if (result == 'refill' && context.mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RefillEntryPage(
            medicineId: medicine['id'] as int,
            name: medicine['name'] as String,
          ),
        ),
      );
      ref.read(refreshProvider.notifier).refresh();
    } else if (result == 'archive' && context.mounted) {
      final yes = await confirmAction(
        context,
        title: S.t(context, 'archiveMedicineQuestion'),
        message: S.t(context, 'archiveHistoryMessage'),
        confirm: S.t(context, 'archiveMedicine'),
      );
      if (yes) {
        await ref.read(databaseProvider).archiveMedicine(medicine['id'] as int);
        await ref.read(notificationServiceProvider).rebuildSchedules();
        ref.read(refreshProvider.notifier).refresh();
      }
    } else if (result == 'delete' && context.mounted) {
      final yes = await confirmAction(
        context,
        title: S.t(context, 'deleteMedicineHistoryQuestion'),
        message: S.t(context, 'permanentDeleteMessage'),
        confirm: S.t(context, 'deletePermanently'),
      );
      if (yes) {
        await ref.read(databaseProvider).deleteMedicine(medicine['id'] as int);
        await ref.read(notificationServiceProvider).rebuildSchedules();
        ref.read(refreshProvider.notifier).refresh();
      }
    }
  }
}

class MedicineFormPage extends ConsumerStatefulWidget {
  const MedicineFormPage({super.key, this.medicineId});
  final int? medicineId;
  @override
  ConsumerState<MedicineFormPage> createState() => _MedicineFormPageState();
}

class _MedicineFormPageState extends ConsumerState<MedicineFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _dose = TextEditingController(text: '1');
  final _prescribedBy = TextEditingController();
  final _stock = TextEditingController(text: '0');
  final _threshold = TextEditingController(text: '5');
  final _warningDays = TextEditingController(text: '7');
  final _instructions = TextEditingController();
  final _notes = TextEditingController();
  final _unit = TextEditingController(text: 'tablet');
  final List<TimeOfDay> _times = [const TimeOfDay(hour: 8, minute: 0)];
  final Set<int> _weekdays = {1, 2, 3, 4, 5, 6, 7};
  final _types = const [
    'Tablet',
    'Capsule',
    'Syrup',
    'Injection',
    'Drops',
    'Powder',
    'Inhaler',
    'Other',
  ];
  final _foodOptions = const [
    'No preference',
    'Before food',
    'After food',
    'With food',
  ];
  String _type = 'Tablet';
  String _food = 'No preference';
  String? _endDate;
  DateTime? _expiryDate;
  String? _photoPath;
  DateTime _start = DateTime.now();
  int? _memberId;
  int? _intervalHours;
  bool _loading = false;
  bool _busy = false;
  bool _trackStock = false;

  @override
  void initState() {
    super.initState();
    if (widget.medicineId != null) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    final medicine = await db.medicine(widget.medicineId!);
    final schedules = await db.schedulesForMedicine(widget.medicineId!);
    if (medicine != null && mounted) {
      setState(() {
        _name.text = medicine['name'] as String;
        _type = medicine['type'] as String;
        _strength.text = medicine['strength'] as String;
        _dose.text = '${medicine['dose']}';
        _unit.text = medicine['unit'] as String;
        _prescribedBy.text = medicine['prescribed_by'] as String;
        _start = DateTime.parse(medicine['start_date'] as String);
        _endDate = medicine['end_date'] as String?;
        _expiryDate = DateTime.tryParse(
          medicine['expiry_date'] as String? ?? '',
        );
        _instructions.text = medicine['instructions'] as String;
        _food = medicine['food'] as String;
        _notes.text = medicine['notes'] as String;
        _photoPath = medicine['photo_path'] as String?;
        _memberId = medicine['member_id'] as int;
        _stock.text = '${medicine['current_quantity'] ?? 0}';
        _threshold.text = '${medicine['refill_threshold'] ?? 5}';
        _warningDays.text = '${medicine['warning_days'] ?? 7}';
        _trackStock = (medicine['tracking_enabled'] as int? ?? 1) == 1;
        if (schedules.isNotEmpty) {
          _times
            ..clear()
            ..addAll(
              schedules.map((s) {
                final parts = (s['time'] as String).split(':');
                return TimeOfDay(
                  hour: int.parse(parts[0]),
                  minute: int.parse(parts[1]),
                );
              }),
            );
          _weekdays
            ..clear()
            ..addAll(
              (schedules.first['weekdays'] as String)
                  .replaceAll('[', '')
                  .replaceAll(']', '')
                  .split(',')
                  .where((e) => e.trim().isNotEmpty)
                  .map((e) => int.parse(e.trim())),
            );
          _intervalHours = schedules.first['interval_hours'] as int?;
        }
      });
    }
    if (mounted) setState(() => _loading = false);
  }

  String _defaultUnitForType(String type) => switch (type) {
    'Tablet' => 'tablet',
    'Capsule' => 'capsule',
    'Syrup' => 'ml',
    'Injection' => 'ml',
    'Drops' => 'drop',
    'Powder' => 'sachet',
    'Inhaler' => 'puff',
    _ => 'dose',
  };

  double _defaultThresholdForType(String type) => switch (type) {
    'Tablet' || 'Capsule' => 5,
    'Syrup' => 30,
    'Injection' => 1,
    'Drops' => 10,
    'Powder' => 1,
    'Inhaler' => 10,
    _ => 1,
  };

  void _changeType(String type) {
    if (type == _type) return;
    final oldDefaultUnit = _defaultUnitForType(_type);
    final oldDefaultThreshold = _defaultThresholdForType(_type);
    final currentUnit = _unit.text.trim();
    final currentThreshold = double.tryParse(_threshold.text.trim());
    setState(() {
      _type = type;
      if (currentUnit.isEmpty || currentUnit == oldDefaultUnit) {
        _unit.text = _defaultUnitForType(type);
      }
      if (currentThreshold == oldDefaultThreshold) {
        _threshold.text = '${_defaultThresholdForType(type)}';
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
    _dose.dispose();
    _prescribedBy.dispose();
    _stock.dispose();
    _threshold.dispose();
    _warningDays.dispose();
    _instructions.dispose();
    _notes.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = Theme.of(context);
    final scheme = appTheme.colorScheme;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: scheme.outlineVariant, width: 1.1),
    );
    final profileInputTheme = appTheme.inputDecorationTheme.copyWith(
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      errorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: scheme.error, width: 1.6),
      ),
    );
    return Theme(
      data: appTheme.copyWith(inputDecorationTheme: profileInputTheme),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.medicineId == null
                ? S.t(context, 'addMedicine')
                : S.t(context, 'editMedicine'),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Form(
                      key: _formKey,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                        children: [
                          _section(S.t(context, 'medicineDetails')),
                          TextFormField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: S.t(context, 'medicineName'),
                              prefixIcon: const Icon(Icons.medication_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? S.t(context, 'enterMedicineName')
                                : null,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _type,
                                  decoration: InputDecoration(
                                    labelText: S.t(context, 'medicineType'),
                                  ),
                                  items: _types
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e,
                                          child: Text(
                                            S.t(context, e.toLowerCase()),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) _changeType(v);
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _strength,
                                  decoration: InputDecoration(
                                    labelText: S.t(context, 'strengthOptional'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _dose,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: S.t(context, 'quantityPerDose'),
                                  ),
                                  validator: (v) =>
                                      (double.tryParse(v ?? '') ?? 0) <= 0
                                      ? S.t(context, 'positiveAmount')
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _unit,
                                  decoration: InputDecoration(
                                    labelText: S.t(context, 'dosageUnit'),
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Consumer(
                            builder: (context, ref, _) => ref
                                .watch(familyMembersProvider)
                                .when(
                                  data: (members) =>
                                      DropdownButtonFormField<int>(
                                        initialValue:
                                            _memberId ??
                                            ref.watch(selectedMemberProvider) ??
                                            (members.isEmpty
                                                ? null
                                                : members.first['id'] as int),
                                        decoration: InputDecoration(
                                          labelText: S.t(
                                            context,
                                            'assignFamilyMember',
                                          ),
                                        ),
                                        items: members
                                            .map(
                                              (m) => DropdownMenuItem(
                                                value: m['id'] as int,
                                                child: Text(
                                                  m['name'] as String,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) =>
                                            setState(() => _memberId = v),
                                      ),
                                  loading: () =>
                                      const LinearProgressIndicator(),
                                  error: (_, _) => Text(
                                    S.t(context, 'loadFamilyMembersError'),
                                  ),
                                ),
                          ),
                          const SizedBox(height: 12),
                          _dateTile(
                            S.t(context, 'startDate'),
                            _start,
                            (d) => setState(() => _start = d),
                          ),
                          const SizedBox(height: 12),
                          _dateTile(
                            S.t(context, 'endDateOptional'),
                            _endDate == null
                                ? null
                                : DateTime.tryParse(_endDate!),
                            (d) => setState(
                              () =>
                                  _endDate = DateFormat('yyyy-MM-dd').format(d),
                            ),
                            onClear: () => setState(() => _endDate = null),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _prescribedBy,
                                  decoration: InputDecoration(
                                    labelText: S.t(
                                      context,
                                      'prescribedByOptional',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _food,
                                  decoration: InputDecoration(
                                    labelText: S.t(context, 'foodInstructions'),
                                  ),
                                  items: _foodOptions
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e,
                                          child: Text(
                                            S.t(context, switch (e) {
                                              'No preference' => 'noPreference',
                                              'Before food' => 'beforeFood',
                                              'After food' => 'afterFood',
                                              'With food' => 'withFood',
                                              _ => e,
                                            }),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) =>
                                      setState(() => _food = v ?? _food),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _instructions,
                            maxLines: 2,
                            decoration: InputDecoration(
                              labelText: S.t(context, 'instructionsOptional'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _notes,
                            maxLines: 2,
                            decoration: InputDecoration(
                              labelText: S.t(context, 'notesOptional'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _pickPhoto,
                            icon: Icon(
                              _photoPath == null
                                  ? Icons.add_a_photo_outlined
                                  : Icons.photo_outlined,
                            ),
                            label: Text(
                              _photoPath == null
                                  ? S.t(context, 'addMedicinePhoto')
                                  : S.t(context, 'changeMedicinePhoto'),
                            ),
                          ),
                          if (_photoPath != null &&
                              File(_photoPath!).existsSync()) ...[
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.file(
                                File(_photoPath!),
                                height: 140,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                          _section(S.t(context, 'schedule')),
                          Text(
                            S.t(context, 'prescriptionTimingSafety'),
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int?>(
                            initialValue: _intervalHours,
                            decoration: InputDecoration(
                              labelText: S.t(context, 'frequencyPattern'),
                            ),
                            items: [
                              DropdownMenuItem<int?>(
                                value: null,
                                child: Text(
                                  S.t(context, 'customScheduledTimes'),
                                ),
                              ),
                              ...[4, 6, 8, 12, 24].map(
                                (h) => DropdownMenuItem<int?>(
                                  value: h,
                                  child: Text(
                                    S
                                        .t(context, 'everyHours')
                                        .replaceFirst('{hours}', '$h'),
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (v) => setState(() {
                              _intervalHours = v;
                              if (v != null && _times.length > 1) {
                                _times.removeRange(1, _times.length);
                              }
                            }),
                          ),
                          const SizedBox(height: 10),
                          ..._times.asMap().entries.map(
                            (e) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.access_time_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              title: Text(
                                _intervalHours == null
                                    ? '${S.t(context, 'doseNumber')} ${e.key + 1}'
                                    : S.t(context, 'firstDose'),
                              ),
                              subtitle: Text(e.value.format(context)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () async {
                                      final time = await showTimePicker(
                                        context: context,
                                        initialTime: e.value,
                                      );
                                      if (time != null) {
                                        setState(() => _times[e.key] = time);
                                      }
                                    },
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  if (_intervalHours == null &&
                                      _times.length > 1)
                                    IconButton(
                                      onPressed: () => setState(
                                        () => _times.removeAt(e.key),
                                      ),
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (_intervalHours == null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () async {
                                  final time = await showTimePicker(
                                    context: context,
                                    initialTime: const TimeOfDay(
                                      hour: 12,
                                      minute: 0,
                                    ),
                                  );
                                  if (time != null) {
                                    setState(() => _times.add(time));
                                  }
                                },
                                icon: const Icon(Icons.add),
                                label: Text(S.t(context, 'addAnotherTime')),
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            S.t(context, 'repeatOn'),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Wrap(
                            spacing: 6,
                            children: List.generate(7, (index) {
                              final day = index + 1;
                              final labels = [
                                S.t(context, 'monday'),
                                S.t(context, 'tuesday'),
                                S.t(context, 'wednesday'),
                                S.t(context, 'thursday'),
                                S.t(context, 'friday'),
                                S.t(context, 'saturday'),
                                S.t(context, 'sunday'),
                              ];
                              return FilterChip(
                                label: Text(labels[index]),
                                selected: _weekdays.contains(day),
                                onSelected: (v) => setState(
                                  () => v
                                      ? _weekdays.add(day)
                                      : _weekdays.remove(day),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 16),
                          Card(
                            child: Column(
                              children: [
                                SwitchListTile.adaptive(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6,
                                  ),
                                  secondary: Icon(
                                    Icons.inventory_2_outlined,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                  title: Text(
                                    S.t(context, 'stockAndRefill'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    S.t(context, 'stockTrackingDescription'),
                                  ),
                                  value: _trackStock,
                                  onChanged: (value) =>
                                      setState(() => _trackStock = value),
                                ),
                                AnimatedCrossFade(
                                  duration: const Duration(milliseconds: 220),
                                  crossFadeState: _trackStock
                                      ? CrossFadeState.showSecond
                                      : CrossFadeState.showFirst,
                                  firstChild: const SizedBox(
                                    width: double.infinity,
                                  ),
                                  secondChild: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      16,
                                    ),
                                    child: Column(
                                      children: [
                                        const Divider(height: 1),
                                        const SizedBox(height: 14),
                                        ValueListenableBuilder<
                                          TextEditingValue
                                        >(
                                          valueListenable: _unit,
                                          builder: (context, unitValue, _) {
                                            final stockUnit =
                                                unitValue.text.trim().isEmpty
                                                ? 'dose'
                                                : unitValue.text.trim();
                                            return Row(
                                              children: [
                                                Expanded(
                                                  child: TextFormField(
                                                    controller: _stock,
                                                    keyboardType:
                                                        const TextInputType.numberWithOptions(
                                                          decimal: true,
                                                        ),
                                                    decoration: InputDecoration(
                                                      labelText: S.t(
                                                        context,
                                                        'currentStock',
                                                      ),
                                                      suffixText: stockUnit,
                                                    ),
                                                    validator: (value) {
                                                      if (!_trackStock) {
                                                        return null;
                                                      }
                                                      final amount =
                                                          double.tryParse(
                                                            value?.trim() ?? '',
                                                          );
                                                      return amount == null ||
                                                              amount < 0
                                                          ? S.t(
                                                              context,
                                                              'nonNegativeAmount',
                                                            )
                                                          : null;
                                                    },
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: TextFormField(
                                                    controller: _threshold,
                                                    keyboardType:
                                                        const TextInputType.numberWithOptions(
                                                          decimal: true,
                                                        ),
                                                    decoration: InputDecoration(
                                                      labelText: S.t(
                                                        context,
                                                        'refillThreshold',
                                                      ),
                                                      suffixText: stockUnit,
                                                    ),
                                                    validator: (value) {
                                                      if (!_trackStock) {
                                                        return null;
                                                      }
                                                      final amount =
                                                          double.tryParse(
                                                            value?.trim() ?? '',
                                                          );
                                                      return amount == null ||
                                                              amount < 0
                                                          ? S.t(
                                                              context,
                                                              'nonNegativeAmount',
                                                            )
                                                          : null;
                                                    },
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                        const SizedBox(height: 12),
                                        TextFormField(
                                          controller: _warningDays,
                                          keyboardType: TextInputType.number,
                                          decoration: InputDecoration(
                                            labelText: S.t(
                                              context,
                                              'warnWithinDays',
                                            ),
                                            suffixText: S.t(context, 'days'),
                                          ),
                                          validator: (value) {
                                            if (!_trackStock) return null;
                                            final days = int.tryParse(
                                              value?.trim() ?? '',
                                            );
                                            return days == null ||
                                                    days < 0 ||
                                                    days > 365
                                                ? S.t(
                                                    context,
                                                    'invalidReminderDays',
                                                  )
                                                : null;
                                          },
                                        ),
                                        const SizedBox(height: 12),
                                        _dateTile(
                                          S.t(context, 'medicineExpiryDate'),
                                          _expiryDate,
                                          (date) => setState(
                                            () => _expiryDate = date,
                                          ),
                                          onClear: () => setState(
                                            () => _expiryDate = null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: _busy ? null : _save,
                            icon: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check),
                            label: Text(
                              _busy ? 'Saving…' : S.t(context, 'save'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 25, bottom: 12),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w800),
    ),
  );

  Widget _dateTile(
    String label,
    DateTime? date,
    ValueChanged<DateTime> onChanged, {
    VoidCallback? onClear,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color:
            theme.inputDecorationTheme.fillColor ?? scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outlineVariant, width: 1.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        title: Text(label),
        subtitle: Text(
          date == null
              ? S.t(context, 'notSet')
              : localizedDateFormat(context, 'd MMM yyyy').format(date),
        ),
        leading: Icon(Icons.calendar_today_outlined, color: scheme.primary),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onClear != null && date != null)
              IconButton(onPressed: onClear, icon: const Icon(Icons.close)),
            IconButton(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null) onChanged(picked);
              },
              icon: const Icon(Icons.edit_calendar_outlined),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPhoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1200,
    );
    if (image == null) return;
    final path = await persistImage(image.path);
    if (mounted) setState(() => _photoPath = path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_weekdays.isEmpty) {
      showMessage(context, S.t(context, 'selectAtLeastOneDay'));
      return;
    }
    if (_times.isEmpty) {
      showMessage(context, S.t(context, 'addAtLeastOneTime'));
      return;
    }
    final member =
        _memberId ??
        ref.read(selectedMemberProvider) ??
        ((await ref.read(databaseProvider).familyMembers()).first['id'] as int);
    setState(() => _busy = true);
    try {
      final times =
          _times
              .map(
                (t) =>
                    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
              )
              .toSet()
              .toList()
            ..sort();
      await ref
          .read(databaseProvider)
          .saveMedicine(
            id: widget.medicineId,
            memberId: member,
            name: _name.text,
            type: _type,
            strength: _strength.text,
            dose: double.parse(_dose.text),
            unit: _unit.text.trim().isEmpty ? 'dose' : _unit.text.trim(),
            prescribedBy: _prescribedBy.text,
            startDate: DateFormat('yyyy-MM-dd').format(_start),
            endDate: _endDate,
            instructions: _instructions.text,
            food: _food,
            notes: _notes.text,
            photoPath: _photoPath,
            stock: double.tryParse(_stock.text) ?? 0,
            refillThreshold: double.tryParse(_threshold.text) ?? 0,
            warningDays: int.tryParse(_warningDays.text) ?? 7,
            trackingEnabled: _trackStock,
            expiryDate: _expiryDate == null
                ? null
                : DateFormat('yyyy-MM-dd').format(_expiryDate!),
            schedules: times
                .map(
                  (time) => <String, Object?>{
                    'time': time,
                    'weekdays': _weekdays.toList()..sort(),
                    'interval_hours': _intervalHours,
                  },
                )
                .toList(),
          );
      await ref.read(notificationServiceProvider).rebuildSchedules();
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        final notificationMessage = S.t(
          context,
          'medicineSavedEnableNotifications',
        );
        final notificationsEnabled = await ref
            .read(notificationServiceProvider)
            .notificationsEnabled();
        if (!mounted) return;
        Navigator.pop(context);
        if (!notificationsEnabled) {
          messenger?.showSnackBar(SnackBar(content: Text(notificationMessage)));
        }
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Could not save medicine: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class RefillEntryPage extends ConsumerStatefulWidget {
  const RefillEntryPage({
    super.key,
    required this.medicineId,
    required this.name,
  });
  final int medicineId;
  final String name;
  @override
  ConsumerState<RefillEntryPage> createState() => _RefillEntryPageState();
}

class _RefillEntryPageState extends ConsumerState<RefillEntryPage> {
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  String _stockUnit = 'units';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadStockUnit();
  }

  Future<void> _loadStockUnit() async {
    final medicine = await ref
        .read(databaseProvider)
        .medicine(widget.medicineId);
    if (mounted && medicine != null) {
      setState(() {
        _stockUnit =
            medicine['stock_unit'] as String? ??
            medicine['unit'] as String? ??
            'units';
      });
    }
  }

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.t(context, 'recordRefill'))),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.name,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: S.t(context, 'quantityPurchased'),
                  suffixText: _stockUnit,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                decoration: InputDecoration(
                  labelText: S.t(context, 'pharmacyOrRefillNote'),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(
                  _busy ? S.t(context, 'saving') : S.t(context, 'addToStock'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  Future<void> _save() async {
    final value = double.tryParse(_quantity.text);
    if (value == null || value <= 0) {
      showMessage(context, S.t(context, 'positiveAmount'));
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(databaseProvider)
          .refillMedicine(widget.medicineId, value, note: _note.text);
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, 'Could not record refill: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class RefillManagementPage extends ConsumerWidget {
  const RefillManagementPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medicines = ref.watch(medicinesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(S.t(context, 'refills'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: medicines.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (items) {
                final trackedItems = items
                    .where(
                      (medicine) =>
                          (medicine['tracking_enabled'] as int? ?? 1) == 1,
                    )
                    .toList();
                if (trackedItems.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: EmptyPanel(
                      icon: Icons.inventory_2_outlined,
                      title: S.t(context, 'noMedicineStockYet'),
                      subtitle: S.t(context, 'trackRemainingQuantity'),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    ...trackedItems.map((m) {
                      final stock =
                          (m['current_quantity'] as num?)?.toDouble() ?? 0;
                      final threshold =
                          (m['refill_threshold'] as num?)?.toDouble() ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.cardStack,
                        ),
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              stock <= threshold
                                  ? Icons.warning_amber_rounded
                                  : Icons.inventory_2_outlined,
                              color: stock <= threshold ? Colors.orange : brand,
                            ),
                            title: Text(
                              m['name'] as String,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${stock.toStringAsFixed(stock == stock.roundToDouble() ? 0 : 1)} ${m['stock_unit']} ${S.t(context, 'remaining').toLowerCase()} · ${S.t(context, 'refillThreshold').toLowerCase()} ${threshold.toStringAsFixed(threshold == threshold.roundToDouble() ? 0 : 1)}',
                            ),
                            trailing: IconButton(
                              onPressed: () =>
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RefillEntryPage(
                                        medicineId: m['id'] as int,
                                        name: m['name'] as String,
                                      ),
                                    ),
                                  ).then(
                                    (_) => ref
                                        .read(refreshProvider.notifier)
                                        .refresh(),
                                  ),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ),
                        ),
                      );
                    }),
                    SectionTitle(S.t(context, 'refillHistory')),
                    ...trackedItems.map((m) => _RefillHistoryTile(medicine: m)),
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

class _RefillHistoryTile extends ConsumerWidget {
  const _RefillHistoryTile({required this.medicine});
  final Map<String, Object?> medicine;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: ref.read(databaseProvider).refillHistory(medicine['id'] as int),
        builder: (context, snapshot) {
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const SizedBox.shrink();
          return Card(
            margin: const EdgeInsets.only(bottom: AppSpacing.cardStack),
            child: ExpansionTile(
              title: Text(medicine['name'] as String),
              subtitle: Text('${rows.length} purchase records'),
              children: rows
                  .map(
                    (r) => ListTile(
                      dense: true,
                      title: Text(
                        '+${r['quantity']} ${medicine['stock_unit']}',
                      ),
                      subtitle: Text(
                        localizedDateFormat(context, 'd MMM yyyy').format(
                              DateTime.parse(r['purchased_at'] as String),
                            ) +
                            ((r['note'] as String).isEmpty
                                ? ''
                                : ' · ${r['note']}'),
                      ),
                    ),
                  )
                  .toList(),
            ),
          );
        },
      );
}
