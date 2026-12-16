import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_health_reminder/data/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'scheduled occurrences are created and taken doses reduce stock once',
    () async {
      final (db, folder) = await _newDatabase();
      final memberId = await db.ensureStarterProfile();
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final medicineId = await _saveMedicine(
        db,
        memberId,
        start: tomorrow,
        times: const ['08:00', '20:00'],
      );

      await db.ensureOccurrences();
      final entries = await db.scheduleForDay(tomorrow);
      expect(entries, hasLength(2));
      expect(
        await db.updateMedicationStatus(entries.first['id'] as int, 'taken'),
        isTrue,
      );
      expect(
        await db.updateMedicationStatus(entries.first['id'] as int, 'taken'),
        isFalse,
      );
      expect(
        await db.updateMedicationStatus(entries.last['id'] as int, 'skipped'),
        isTrue,
      );

      final medicine = await db.medicine(medicineId);
      expect((medicine!['current_quantity'] as num).toDouble(), 4);
      final history = await db.history(
        from: DateTime(tomorrow.year, tomorrow.month, tomorrow.day),
        to: DateTime(
          tomorrow.year,
          tomorrow.month,
          tomorrow.day,
        ).add(const Duration(days: 1)),
      );
      expect(
        history.map((e) => e['status']),
        containsAll(['taken', 'skipped']),
      );

      await db.close();
      await folder.delete(recursive: true);
    },
  );

  test(
    'water intake and target remain attached to the family profile',
    () async {
      final (db, folder) = await _newDatabase();
      final memberId = await db.ensureStarterProfile();
      await db.saveWaterGoal(
        memberId,
        targetMl: 1800,
        remindersEnabled: false,
        intervalMinutes: 120,
        wakeTime: '07:30',
        bedtime: '21:30',
      );
      await db.addWater(memberId, 250);
      await db.addWater(memberId, 500);

      final goal = await db.waterGoal(memberId);
      final today = DateTime.now();
      final logs = await db.waterLogs(
        DateTime(today.year, today.month, today.day),
        DateTime(
          today.year,
          today.month,
          today.day,
        ).add(const Duration(days: 1)),
        memberId: memberId,
      );
      expect(goal['target_ml'], 1800);
      expect(
        logs.fold<int>(0, (sum, row) => sum + (row['amount_ml'] as int)),
        750,
      );
      await expectLater(db.addWater(memberId, 0), throwsArgumentError);

      await db.close();
      await folder.delete(recursive: true);
    },
  );

  test(
    'data export and restore preserve family, medicine and history rows',
    () async {
      final (source, sourceFolder) = await _newDatabase();
      final (target, targetFolder) = await _newDatabase();
      final memberId = await source.ensureStarterProfile();
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final medicineId = await _saveMedicine(
        source,
        memberId,
        start: tomorrow,
        times: const ['08:00'],
      );
      await source.ensureOccurrences();
      final entry = (await source.scheduleForDay(tomorrow)).single;
      await source.updateMedicationStatus(entry['id'] as int, 'taken');
      await source.refillMedicine(medicineId, 6, note: 'Local restore check');
      await source.addWater(memberId, 300);

      final backup = await source.exportAll();
      await target.restoreAll(backup);

      expect((await target.familyMembers()).length, 1);
      expect((await target.medicines()).single['name'], 'Daily vitamin');
      expect(
        (await target.history(
          from: DateTime(tomorrow.year, tomorrow.month, tomorrow.day),
          to: DateTime(
            tomorrow.year,
            tomorrow.month,
            tomorrow.day,
          ).add(const Duration(days: 1)),
        )).single['status'],
        'taken',
      );
      expect((await target.refillHistory(medicineId)).single['quantity'], 6);

      await source.close();
      await target.close();
      await sourceFolder.delete(recursive: true);
      await targetFolder.delete(recursive: true);
    },
  );

  test('health feature settings, local records and dismissed suggestions persist and restore', () async {
    final (source, sourceFolder) = await _newDatabase();
    final (target, targetFolder) = await _newDatabase();
    final memberId = await source.ensureStarterProfile();
    await source.setHealthFeatureEnabled(
      'health_vitals',
      true,
      setup: {'reminders': false},
    );
    await source.saveHealthRecord(
      featureKey: 'health_vitals',
      memberId: memberId,
      title: 'Blood pressure',
      category: 'bloodPressure',
      value: 118,
      secondaryValue: 76,
      recordedAt: DateTime.now().toIso8601String(),
      metadata: const {'source': 'manual'},
    );
    await source.dismissHealthSuggestion('prescription_locker');

    final backup = await source.exportAll();
    await target.restoreAll(backup);

    expect(await target.healthFeatureEnabled('health_vitals'), isTrue);
    expect(await target.healthFeatureSetup('health_vitals'), {
      'reminders': false,
    });
    final record = (await target.healthRecords(
      featureKey: 'health_vitals',
      memberId: memberId,
    )).single;
    expect(record['value'], 118.0);
    expect(record['secondary_value'], 76.0);
    expect(
      await target.dismissedHealthSuggestions(),
      contains('prescription_locker'),
    );

    await source.close();
    await target.close();
    await sourceFolder.delete(recursive: true);
    await targetFolder.delete(recursive: true);
  });

  test(
    'SQLite contents persist after closing and reopening the database',
    () async {
      final (db, folder) = await _newDatabase();
      final memberId = await db.ensureStarterProfile();
      await _saveMedicine(
        db,
        memberId,
        start: DateTime.now().add(const Duration(days: 1)),
        times: const ['09:00'],
      );
      await db.close();

      final reopened = AppDatabase(
        databasePath: p.join(folder.path, 'medicine.db'),
      );
      expect(
        (await reopened.medicines()).map((e) => e['name']),
        contains('Daily vitamin'),
      );
      await reopened.close();
      await folder.delete(recursive: true);
    },
  );

  test('weekday schedules are idempotent and edit, pause, resume and archive correctly', () async {
    final (db, folder) = await _newDatabase();
    final memberId = await db.ensureStarterProfile();
    final tomorrow = DateTime.now();
    final scheduledDay = DateTime(
      tomorrow.year,
      tomorrow.month,
      tomorrow.day,
    ).add(const Duration(days: 1));
    final medicineId = await _saveMedicine(
      db,
      memberId,
      start: scheduledDay,
      times: const ['08:00'],
      weekdays: [scheduledDay.weekday],
    );

    await db.ensureOccurrences();
    await db.ensureOccurrences();
    expect(await db.scheduleForDay(scheduledDay), hasLength(1));
    expect(
      await db.scheduleForDay(scheduledDay.add(const Duration(days: 1))),
      isEmpty,
    );

    await _saveMedicine(
      db,
      memberId,
      id: medicineId,
      start: scheduledDay,
      times: const ['09:30'],
      weekdays: [scheduledDay.weekday],
    );
    await db.ensureOccurrences();
    final edited = await db.scheduleForDay(scheduledDay);
    expect(edited, hasLength(1));
    expect(edited.single['scheduled_at'], contains('T09:30:'));

    await db.setMedicinePaused(medicineId, true);
    await db.ensureOccurrences();
    expect(await db.scheduleForDay(scheduledDay), isEmpty);
    await db.setMedicinePaused(medicineId, false);
    await db.ensureOccurrences();
    expect(await db.scheduleForDay(scheduledDay), hasLength(1));

    await db.archiveMedicine(medicineId);
    expect(await db.medicines(), isEmpty);
    expect(await db.medicines(includeArchived: true), hasLength(1));

    await db.close();
    await folder.delete(recursive: true);
  });

  test(
    'missed doses do not consume stock and refills update stock history',
    () async {
      final (db, folder) = await _newDatabase();
      final memberId = await db.ensureStarterProfile();
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final medicineId = await _saveMedicine(
        db,
        memberId,
        start: yesterday,
        times: const ['08:00'],
      );
      await db.ensureOccurrences();

      final missed = await db.scheduleForDay(yesterday);
      expect(missed, isNotEmpty);
      expect(missed.every((row) => row['status'] == 'missed'), isTrue);
      expect((await db.medicine(medicineId))!['current_quantity'], 5);

      await db.refillMedicine(medicineId, 6, note: 'Purchased at pharmacy');
      expect((await db.medicine(medicineId))!['current_quantity'], 11);
      final refills = await db.refillHistory(medicineId);
      expect(refills.single['quantity'], 6);
      expect(refills.single['note'], 'Purchased at pharmacy');

      await db.close();
      await folder.delete(recursive: true);
    },
  );

  test(
    'permanent medicine deletion removes dependent history and refills',
    () async {
      final (db, folder) = await _newDatabase();
      final memberId = await db.ensureStarterProfile();
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final medicineId = await _saveMedicine(
        db,
        memberId,
        start: yesterday,
        times: const ['08:00'],
      );
      await db.ensureOccurrences();
      await db.refillMedicine(medicineId, 3);

      await db.deleteMedicine(medicineId);

      expect(await db.medicine(medicineId), isNull);
      expect(await db.medicines(), isEmpty);
      expect(await db.refillHistory(medicineId), isEmpty);
      expect(
        await db.history(
          from: DateTime.now().subtract(const Duration(days: 30)),
          to: DateTime.now().add(const Duration(days: 1)),
        ),
        isEmpty,
      );

      await db.close();
      await folder.delete(recursive: true);
    },
  );
}

Future<(AppDatabase, Directory)> _newDatabase() async {
  final folder = await Directory.systemTemp.createTemp('medicine-health-test-');
  final database = AppDatabase(
    databasePath: p.join(folder.path, 'medicine.db'),
  );
  await database.database;
  return (database, folder);
}

Future<int> _saveMedicine(
  AppDatabase db,
  int memberId, {
  int? id,
  required DateTime start,
  required List<String> times,
  List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
}) {
  return db.saveMedicine(
    id: id,
    memberId: memberId,
    name: 'Daily vitamin',
    type: 'Tablet',
    strength: '10 mg',
    dose: 1,
    unit: 'tablet',
    prescribedBy: '',
    startDate: AppDatabase.dateKey(start),
    instructions: '',
    food: 'After food',
    notes: '',
    stock: 5,
    refillThreshold: 1,
    warningDays: 7,
    schedules: times
        .map(
          (time) => <String, Object?>{
            'time': time,
            'weekdays': weekdays,
            'interval_hours': null,
          },
        )
        .toList(),
  );
}
