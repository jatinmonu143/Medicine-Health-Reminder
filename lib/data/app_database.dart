import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local-first SQLite store. Schema changes are versioned in [onUpgrade].
class AppDatabase {
  AppDatabase({this.databasePath});

  final String? databasePath;
  Database? _database;

  static const schemaVersion = 6;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final path =
        databasePath ?? p.join(await getDatabasesPath(), 'medicine_health.db');
    _database = await openDatabase(
      path,
      version: schemaVersion,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) => _createSchema(db),
      onUpgrade: (db, oldVersion, newVersion) =>
          _upgradeSchema(db, oldVersion, newVersion),
    );
    await ensureStarterProfile();
    return _database!;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> _createSchema(DatabaseExecutor db) async {
    await db.execute('''CREATE TABLE family_members (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      relationship TEXT NOT NULL DEFAULT '',
      birth_date TEXT,
      notes TEXT NOT NULL DEFAULT '',
      avatar_path TEXT,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL
    )''');
    await db.execute('''CREATE TABLE medicines (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      member_id INTEGER NOT NULL REFERENCES family_members(id),
      name TEXT NOT NULL,
      type TEXT NOT NULL,
      strength TEXT NOT NULL DEFAULT '',
      dose REAL NOT NULL DEFAULT 1,
      unit TEXT NOT NULL DEFAULT 'tablet',
      prescribed_by TEXT NOT NULL DEFAULT '',
      start_date TEXT NOT NULL,
      end_date TEXT,
      instructions TEXT NOT NULL DEFAULT '',
      food TEXT NOT NULL DEFAULT 'No preference',
      notes TEXT NOT NULL DEFAULT '',
      photo_path TEXT,
      paused INTEGER NOT NULL DEFAULT 0,
      archived_at TEXT,
      created_at TEXT NOT NULL
    )''');
    await db.execute('''CREATE TABLE medicine_schedules (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medicine_id INTEGER NOT NULL REFERENCES medicines(id) ON DELETE CASCADE,
      time TEXT NOT NULL,
      weekdays TEXT NOT NULL DEFAULT '[1,2,3,4,5,6,7]',
      interval_hours INTEGER
    )''');
    await db.execute('''CREATE TABLE medication_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medicine_id INTEGER NOT NULL REFERENCES medicines(id),
      schedule_id INTEGER REFERENCES medicine_schedules(id) ON DELETE SET NULL,
      scheduled_at TEXT NOT NULL,
      actual_at TEXT,
      dose REAL NOT NULL,
      status TEXT NOT NULL DEFAULT 'upcoming',
      snooze_until TEXT,
      created_at TEXT NOT NULL,
      UNIQUE(medicine_id, scheduled_at)
    )''');
    await db.execute('''CREATE TABLE medicine_stock (
      medicine_id INTEGER PRIMARY KEY REFERENCES medicines(id) ON DELETE CASCADE,
      current_quantity REAL NOT NULL DEFAULT 0,
      unit TEXT NOT NULL DEFAULT 'tablet',
      refill_threshold REAL NOT NULL DEFAULT 0,
      warning_days INTEGER NOT NULL DEFAULT 7,
      expiry_date TEXT,
      tracking_enabled INTEGER NOT NULL DEFAULT 1
    )''');
    await db.execute('''CREATE TABLE refill_history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medicine_id INTEGER NOT NULL REFERENCES medicines(id),
      quantity REAL NOT NULL,
      purchased_at TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT ''
    )''');
    await db.execute('''CREATE TABLE water_goals (
      member_id INTEGER PRIMARY KEY REFERENCES family_members(id) ON DELETE CASCADE,
      target_ml INTEGER NOT NULL DEFAULT 0,
      reminders_enabled INTEGER NOT NULL DEFAULT 0,
      interval_minutes INTEGER NOT NULL DEFAULT 120,
      wake_time TEXT NOT NULL DEFAULT '08:00',
      bedtime TEXT NOT NULL DEFAULT '22:00'
    )''');
    await db.execute('''CREATE TABLE water_intake_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      member_id INTEGER NOT NULL REFERENCES family_members(id),
      amount_ml INTEGER NOT NULL,
      consumed_at TEXT NOT NULL
    )''');
    await _createBmiTable(db);
    await _createHealthFeatureTables(db);
    await db.execute('''CREATE TABLE notification_settings (
      id INTEGER PRIMARY KEY CHECK(id = 1),
      enabled INTEGER NOT NULL DEFAULT 0,
      quiet_start TEXT NOT NULL DEFAULT '22:00',
      quiet_end TEXT NOT NULL DEFAULT '07:00',
      snooze_minutes INTEGER NOT NULL DEFAULT 10,
      repeat_minutes INTEGER NOT NULL DEFAULT 0,
      sound_enabled INTEGER NOT NULL DEFAULT 1,
      vibration_enabled INTEGER NOT NULL DEFAULT 1
    )''');
    await db.execute('''CREATE TABLE app_settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )''');
    await db.insert('notification_settings', {'id': 1});
    await db.insert('app_settings', {'key': 'theme', 'value': 'dark'});
    await db.insert('app_settings', {'key': 'locale', 'value': 'en'});
  }

  Future<void> _upgradeSchema(
    DatabaseExecutor db,
    int oldVersion,
    int newVersion,
  ) async {
    // Add future migrations as guarded, sequential version steps, preserving local data.
    if (oldVersion < 2) {
      await db.execute(
        "UPDATE app_settings SET value = 'dark' "
        "WHERE key = 'theme' AND value = 'system'",
      );
    }
    if (oldVersion < 3) await _createBmiTable(db);
    if (oldVersion < 4) await _createHealthFeatureTables(db);
    if (oldVersion < 5) {
      await db.execute(
        'ALTER TABLE medicine_stock ADD COLUMN expiry_date TEXT',
      );
    }
    if (oldVersion < 6) {
      await db.execute(
        'ALTER TABLE medicine_stock ADD COLUMN tracking_enabled INTEGER NOT NULL DEFAULT 1',
      );
    }
  }

  Future<void> _createHealthFeatureTables(DatabaseExecutor db) async {
    await db.execute('''CREATE TABLE health_feature_settings (
      feature_key TEXT PRIMARY KEY,
      enabled INTEGER NOT NULL DEFAULT 0,
      setup_json TEXT NOT NULL DEFAULT '{}',
      updated_at TEXT NOT NULL
    )''');
    await db.execute('''CREATE TABLE health_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      feature_key TEXT NOT NULL,
      member_id INTEGER NOT NULL REFERENCES family_members(id) ON DELETE CASCADE,
      title TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      value REAL,
      secondary_value REAL,
      recorded_at TEXT NOT NULL,
      attachment_path TEXT,
      metadata TEXT NOT NULL DEFAULT '{}',
      created_at TEXT NOT NULL
    )''');
    await db.execute('''CREATE INDEX health_records_feature_date
      ON health_records(feature_key, recorded_at DESC)''');
    await db.execute('''CREATE TABLE health_suggestions (
      feature_key TEXT PRIMARY KEY,
      dismissed_at TEXT,
      viewed_at TEXT
    )''');
  }

  Future<void> _createBmiTable(DatabaseExecutor db) async {
    await db.execute('''CREATE TABLE bmi_measurements (
      member_id INTEGER PRIMARY KEY REFERENCES family_members(id) ON DELETE CASCADE,
      height_cm REAL NOT NULL,
      weight_kg REAL NOT NULL,
      bmi REAL NOT NULL,
      birth_date TEXT NOT NULL,
      age_months REAL NOT NULL,
      reference_sex TEXT,
      updated_at TEXT NOT NULL
    )''');
  }

  Future<int> ensureStarterProfile() async {
    final db = await database;
    final profiles = await db.query('family_members', limit: 1);
    if (profiles.isNotEmpty) return profiles.first['id'] as int;
    final id = await db.insert('family_members', {
      'name': 'Me',
      'relationship': 'Myself',
      'created_at': DateTime.now().toIso8601String(),
    });
    await db.insert('water_goals', {'member_id': id});
    return id;
  }

  Future<List<Map<String, Object?>>> familyMembers({
    bool activeOnly = true,
  }) async {
    final db = await database;
    return db.query(
      'family_members',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'id',
    );
  }

  Future<Map<String, Object?>?> familyMember(int id) async {
    final rows = await (await database).query(
      'family_members',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> saveFamilyMember({
    int? id,
    required String name,
    required String relationship,
    String? birthDate,
    String notes = '',
    String? avatarPath,
  }) async {
    final db = await database;
    final values = <String, Object?>{
      'name': name.trim(),
      'relationship': relationship.trim(),
      'birth_date': birthDate,
      'notes': notes.trim(),
      'avatar_path': avatarPath,
      'is_active': 1,
    };
    if (id == null) {
      values['created_at'] = DateTime.now().toIso8601String();
      final memberId = await db.insert('family_members', values);
      await db.insert('water_goals', {'member_id': memberId});
      return memberId;
    }
    await db.update('family_members', values, where: 'id = ?', whereArgs: [id]);
    return id;
  }

  Future<void> setMemberActive(int id, bool active) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'family_members',
        {'is_active': active ? 1 : 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (!active) {
        final now = DateTime.now().toIso8601String();
        await txn.rawDelete(
          '''DELETE FROM medication_logs WHERE medicine_id IN (SELECT id FROM medicines WHERE member_id = ?)
          AND ((status = 'upcoming' AND scheduled_at >= ?) OR (status = 'snoozed' AND snooze_until >= ?))''',
          [id, now, now],
        );
      }
    });
  }

  Future<Map<String, Object?>?> bmiMeasurement(int memberId) async {
    final rows = await (await database).query(
      'bmi_measurements',
      where: 'member_id = ?',
      whereArgs: [memberId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> saveBmiMeasurement({
    required int memberId,
    required double heightCm,
    required double weightKg,
    required double bmi,
    required String birthDate,
    required double ageMonths,
    String? referenceSex,
  }) async {
    await (await database).insert('bmi_measurements', {
      'member_id': memberId,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'bmi': bmi,
      'birth_date': birthDate,
      'age_months': ageMonths,
      'reference_sex': referenceSex,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, bool>> healthFeatureSettings() async {
    final rows = await (await database).query('health_feature_settings');
    return {
      for (final row in rows) row['feature_key'] as String: row['enabled'] == 1,
    };
  }

  Future<bool> healthFeatureEnabled(String key) async {
    final rows = await (await database).query(
      'health_feature_settings',
      columns: ['enabled'],
      where: 'feature_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isNotEmpty && rows.first['enabled'] == 1;
  }

  Future<void> setHealthFeatureEnabled(
    String key,
    bool enabled, {
    Map<String, Object?>? setup,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.insert('health_feature_settings', {
      'feature_key': key,
      'enabled': enabled ? 1 : 0,
      'setup_json': jsonEncode(setup ?? const <String, Object?>{}),
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    await db.update(
      'health_feature_settings',
      {
        'enabled': enabled ? 1 : 0,
        'updated_at': now,
        if (setup != null) 'setup_json': jsonEncode(setup),
      },
      where: 'feature_key = ?',
      whereArgs: [key],
    );
  }

  Future<Map<String, Object?>> healthFeatureSetup(String key) async {
    final rows = await (await database).query(
      'health_feature_settings',
      columns: ['setup_json'],
      where: 'feature_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return const {};
    try {
      final decoded = jsonDecode(rows.first['setup_json'] as String);
      return decoded is Map ? Map<String, Object?>.from(decoded) : const {};
    } catch (_) {
      return const {};
    }
  }

  Future<List<Map<String, Object?>>> healthRecords({
    required String featureKey,
    int? memberId,
    String? search,
  }) async {
    final where = <String>['feature_key = ?'];
    final args = <Object?>[featureKey];
    if (memberId != null) {
      where.add('member_id = ?');
      args.add(memberId);
    }
    if (search != null && search.trim().isNotEmpty) {
      where.add('(title LIKE ? OR category LIKE ? OR note LIKE ?)');
      final query = '%${search.trim()}%';
      args.addAll([query, query, query]);
    }
    return (await database).query(
      'health_records',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'recorded_at DESC, id DESC',
    );
  }

  Future<Map<String, int>> healthRecordCounts() async {
    final rows = await (await database).rawQuery(
      'SELECT feature_key, COUNT(*) AS count FROM health_records GROUP BY feature_key',
    );
    return {
      for (final row in rows)
        row['feature_key'] as String: (row['count'] as num).toInt(),
    };
  }

  Future<Map<String, Map<String, Object?>>> healthFeatureDashboardSummary(
    int memberId,
  ) async {
    final rows = await (await database).rawQuery(
      '''SELECT feature_key, COUNT(*) AS record_count,
      MAX(recorded_at) AS latest_at
      FROM health_records WHERE member_id = ? GROUP BY feature_key''',
      [memberId],
    );
    return {
      for (final row in rows)
        row['feature_key'] as String: {
          'record_count': (row['record_count'] as num).toInt(),
          'latest_at': row['latest_at'] as String?,
        },
    };
  }

  Future<int> saveHealthRecord({
    int? id,
    required String featureKey,
    required int memberId,
    required String title,
    String category = '',
    String note = '',
    double? value,
    double? secondaryValue,
    required String recordedAt,
    String? attachmentPath,
    Map<String, Object?> metadata = const {},
  }) async {
    final db = await database;
    final record = <String, Object?>{
      'feature_key': featureKey,
      'member_id': memberId,
      'title': title.trim(),
      'category': category.trim(),
      'note': note.trim(),
      'value': value,
      'secondary_value': secondaryValue,
      'recorded_at': recordedAt,
      'attachment_path': attachmentPath,
      'metadata': jsonEncode(metadata),
      'created_at': DateTime.now().toIso8601String(),
    };
    if (id == null) return db.insert('health_records', record);
    record.remove('created_at');
    await db.update('health_records', record, where: 'id = ?', whereArgs: [id]);
    return id;
  }

  Future<void> deleteHealthRecord(int id) async {
    await (await database).delete(
      'health_records',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Set<String>> dismissedHealthSuggestions() async {
    final rows = await (await database).query(
      'health_suggestions',
      columns: ['feature_key'],
      where: 'dismissed_at IS NOT NULL',
    );
    return {for (final row in rows) row['feature_key'] as String};
  }

  Future<void> dismissHealthSuggestion(String key) async {
    await (await database).insert('health_suggestions', {
      'feature_key': key,
      'dismissed_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> refreshHealthSuggestion(String key) async {
    await (await database).delete(
      'health_suggestions',
      where: 'feature_key = ?',
      whereArgs: [key],
    );
  }

  Future<List<Map<String, Object?>>> medicines({
    int? memberId,
    bool includeArchived = false,
  }) async {
    final db = await database;
    final where = <String>['f.is_active = 1'];
    final args = <Object?>[];
    if (!includeArchived) where.add('m.archived_at IS NULL');
    if (memberId != null) {
      where.add('m.member_id = ?');
      args.add(memberId);
    }
    return db.rawQuery(
      '''SELECT m.*, f.name AS member_name, s.current_quantity,
      s.refill_threshold, s.warning_days, s.unit AS stock_unit, s.expiry_date,
      s.tracking_enabled
      FROM medicines m JOIN family_members f ON f.id = m.member_id
      LEFT JOIN medicine_stock s ON s.medicine_id = m.id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'} ORDER BY m.name COLLATE NOCASE''',
      args,
    );
  }

  Future<Map<String, Object?>?> medicine(int id) async {
    final rows = await medicines(includeArchived: true);
    for (final row in rows) {
      if (row['id'] == id) return row;
    }
    return null;
  }

  Future<List<Map<String, Object?>>> schedulesForMedicine(int id) async {
    final db = await database;
    return db.query(
      'medicine_schedules',
      where: 'medicine_id = ?',
      whereArgs: [id],
      orderBy: 'time',
    );
  }

  Future<int> saveMedicine({
    int? id,
    required int memberId,
    required String name,
    required String type,
    required String strength,
    required double dose,
    required String unit,
    required String prescribedBy,
    required String startDate,
    String? endDate,
    required String instructions,
    required String food,
    required String notes,
    String? photoPath,
    required double stock,
    required double refillThreshold,
    required int warningDays,
    bool trackingEnabled = true,
    String? expiryDate,
    required List<Map<String, Object?>> schedules,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final values = <String, Object?>{
        'member_id': memberId,
        'name': name.trim(),
        'type': type,
        'strength': strength.trim(),
        'dose': dose,
        'unit': unit,
        'prescribed_by': prescribedBy.trim(),
        'start_date': startDate,
        'end_date': endDate,
        'instructions': instructions.trim(),
        'food': food,
        'notes': notes.trim(),
        'photo_path': photoPath,
      };
      late final int medicineId;
      if (id == null) {
        values['created_at'] = DateTime.now().toIso8601String();
        medicineId = await txn.insert('medicines', values);
        await txn.insert('medicine_stock', {
          'medicine_id': medicineId,
          'current_quantity': trackingEnabled ? stock : 0,
          'unit': unit,
          'refill_threshold': refillThreshold,
          'warning_days': warningDays,
          'expiry_date': expiryDate,
          'tracking_enabled': trackingEnabled ? 1 : 0,
        });
      } else {
        medicineId = id;
        await txn.update('medicines', values, where: 'id = ?', whereArgs: [id]);
        final stockValues = <String, Object?>{
          'tracking_enabled': trackingEnabled ? 1 : 0,
          if (trackingEnabled) ...{
            'current_quantity': stock,
            'unit': unit,
            'refill_threshold': refillThreshold,
            'warning_days': warningDays,
            'expiry_date': expiryDate,
          },
        };
        final updatedStock = await txn.update(
          'medicine_stock',
          stockValues,
          where: 'medicine_id = ?',
          whereArgs: [id],
        );
        if (updatedStock == 0) {
          await txn.insert('medicine_stock', {
            'medicine_id': medicineId,
            'current_quantity': trackingEnabled ? stock : 0,
            'unit': unit,
            'refill_threshold': refillThreshold,
            'warning_days': warningDays,
            'expiry_date': expiryDate,
            'tracking_enabled': trackingEnabled ? 1 : 0,
          });
        }
        final now = DateTime.now().toIso8601String();
        await txn.delete(
          'medication_logs',
          where: "medicine_id = ? AND ((status = 'upcoming' AND scheduled_at >= ?) OR (status = 'snoozed' AND snooze_until >= ?))",
          whereArgs: [id, now, now],
        );
        await txn.delete(
          'medicine_schedules',
          where: 'medicine_id = ?',
          whereArgs: [id],
        );
      }
      for (final schedule in schedules) {
        await txn.insert('medicine_schedules', {
          'medicine_id': medicineId,
          'time': schedule['time'],
          'weekdays': jsonEncode(schedule['weekdays'] ?? [1, 2, 3, 4, 5, 6, 7]),
          'interval_hours': schedule['interval_hours'],
        });
      }
      return medicineId;
    });
  }

  Future<void> setMedicinePaused(int id, bool paused) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'medicines',
        {'paused': paused ? 1 : 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (paused) {
        final now = DateTime.now().toIso8601String();
        await txn.delete(
          'medication_logs',
          where: "medicine_id = ? AND ((status = 'upcoming' AND scheduled_at >= ?) OR (status = 'snoozed' AND snooze_until >= ?))",
          whereArgs: [id, now, now],
        );
      }
    });
  }

  /// Archives a medicine so its completed and missed history remains available.
  Future<void> archiveMedicine(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'medicines',
        {'archived_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
      final now = DateTime.now().toIso8601String();
      await txn.delete(
        'medication_logs',
        where: "medicine_id = ? AND ((status = 'upcoming' AND scheduled_at >= ?) OR (status = 'snoozed' AND snooze_until >= ?))",
        whereArgs: [id, now, now],
      );
    });
  }

  /// Permanently removes a medicine and its dependent logs and refill history.
  Future<void> deleteMedicine(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'medication_logs',
        where: 'medicine_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'refill_history',
        where: 'medicine_id = ?',
        whereArgs: [id],
      );
      await txn.delete('medicines', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> ensureOccurrences({
    int daysBack = 14,
    int daysAhead = 21,
  }) async {
    final db = await database;
    final now = DateTime.now();
    final active = await db.rawQuery(
      '''SELECT m.*, s.id AS schedule_id, s.time, s.weekdays,
      s.interval_hours, fs.current_quantity
      FROM medicines m JOIN medicine_schedules s ON s.medicine_id = m.id
      LEFT JOIN medicine_stock fs ON fs.medicine_id = m.id
      JOIN family_members f ON f.id = m.member_id AND f.is_active = 1
      WHERE m.archived_at IS NULL AND m.paused = 0''',
    );
    await db.transaction((txn) async {
      for (var offset = -daysBack; offset <= daysAhead; offset++) {
        final day = DateTime(
          now.year,
          now.month,
          now.day,
        ).add(Duration(days: offset));
        final dateKey = _dateKey(day);
        for (final row in active) {
          if (dateKey.compareTo(
                (row['start_date'] as String).substring(0, 10),
              ) <
              0) {
            continue;
          }
          final end = row['end_date'] as String?;
          if (end != null && dateKey.compareTo(end.substring(0, 10)) > 0) {
            continue;
          }
          final weekdays = (jsonDecode(row['weekdays'] as String) as List)
              .cast<num>()
              .map((n) => n.toInt())
              .toSet();
          if (!weekdays.contains(day.weekday)) continue;
          final parts = (row['time'] as String).split(':');
          var scheduled = DateTime(
            day.year,
            day.month,
            day.day,
            int.parse(parts[0]),
            int.parse(parts[1]),
          );
          final interval = row['interval_hours'] as int?;
          final times = <DateTime>[];
          if (interval != null && interval > 0) {
            while (scheduled.day == day.day) {
              times.add(scheduled);
              scheduled = scheduled.add(Duration(hours: interval));
            }
          } else {
            times.add(scheduled);
          }
          for (final at in times) {
            await txn.insert('medication_logs', {
              'medicine_id': row['id'],
              'schedule_id': row['schedule_id'],
              'scheduled_at': at.toIso8601String(),
              'dose': row['dose'],
              'status': 'upcoming',
              'created_at': now.toIso8601String(),
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }
      }
    });
    await markOverdue();
  }

  Future<int> markOverdue() async {
    final db = await database;
    final cutoff = DateTime.now()
        .subtract(const Duration(minutes: 30))
        .toIso8601String();
    final missedUpcoming = await db.rawUpdate(
      "UPDATE medication_logs SET status = 'missed' WHERE status = 'upcoming' AND scheduled_at < ?",
      [cutoff],
    );
    final missedSnoozed = await db.rawUpdate(
      "UPDATE medication_logs SET status = 'missed' WHERE status = 'snoozed' AND snooze_until IS NOT NULL AND snooze_until < ?",
      [cutoff],
    );
    return missedUpcoming + missedSnoozed;
  }

  Future<List<Map<String, Object?>>> scheduleForDay(
    DateTime day, {
    int? memberId,
  }) async {
    final db = await database;
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final whereMember = memberId == null ? '' : 'AND f.id = ?';
    final args = memberId == null
        ? <Object?>[start.toIso8601String(), end.toIso8601String()]
        : <Object?>[start.toIso8601String(), end.toIso8601String(), memberId];
    return db.rawQuery(
      '''SELECT l.*, m.name AS medicine_name, m.type, m.strength, m.unit,
      m.food, m.instructions, m.photo_path, f.name AS member_name, s.current_quantity,
      s.refill_threshold
      FROM medication_logs l JOIN medicines m ON m.id = l.medicine_id
      JOIN family_members f ON f.id = m.member_id
      LEFT JOIN medicine_stock s ON s.medicine_id = m.id
      WHERE l.scheduled_at >= ? AND l.scheduled_at < ? $whereMember
      ORDER BY l.scheduled_at''',
      args,
    );
  }

  Future<Map<String, Object?>?> logDetails(int logId) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''SELECT l.*, m.name AS medicine_name, m.strength, m.unit,
      f.name AS member_name FROM medication_logs l JOIN medicines m ON m.id = l.medicine_id
      JOIN family_members f ON f.id = m.member_id WHERE l.id = ? LIMIT 1''',
      [logId],
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<bool> updateMedicationStatus(
    int logId,
    String status, {
    int? snoozeMinutes,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'medication_logs',
        where: 'id = ?',
        whereArgs: [logId],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final row = rows.first;
      final currentStatus = row['status'] as String;
      final canUpdatePending = ['upcoming', 'snoozed'].contains(currentStatus);
      final canUpdateLateDose =
          currentStatus == 'missed' &&
          (status == 'taken' || status == 'snoozed');
      if (!canUpdatePending && !canUpdateLateDose) return false;
      final now = DateTime.now();
      final update = <String, Object?>{
        'status': status,
        'actual_at': status == 'taken' ? now.toIso8601String() : null,
        'snooze_until': status == 'snoozed'
            ? now.add(Duration(minutes: snoozeMinutes ?? 10)).toIso8601String()
            : null,
      };
      final changed = await txn.update(
        'medication_logs',
        update,
        where: canUpdateLateDose
            ? "id = ? AND status = 'missed'"
            : "id = ? AND status IN ('upcoming', 'snoozed')",
        whereArgs: [logId],
      );
      if (changed == 1 && status == 'taken') {
        final stock = await txn.query(
          'medicine_stock',
          where: 'medicine_id = ?',
          whereArgs: [row['medicine_id']],
          limit: 1,
        );
        if (stock.isNotEmpty && stock.first['tracking_enabled'] != 0) {
          final left =
              ((stock.first['current_quantity'] as num).toDouble() -
                      (row['dose'] as num).toDouble())
                  .clamp(0, double.infinity);
          await txn.update(
            'medicine_stock',
            {'current_quantity': left},
            where: 'medicine_id = ?',
            whereArgs: [row['medicine_id']],
          );
        }
      }
      return changed == 1;
    });
  }

  Future<List<Map<String, Object?>>> history({
    required DateTime from,
    required DateTime to,
    int? memberId,
    int? medicineId,
    String search = '',
  }) async {
    final db = await database;
    final where = <String>['l.scheduled_at >= ?', 'l.scheduled_at < ?'];
    final args = <Object?>[from.toIso8601String(), to.toIso8601String()];
    if (memberId != null) {
      where.add('m.member_id = ?');
      args.add(memberId);
    }
    if (medicineId != null) {
      where.add('m.id = ?');
      args.add(medicineId);
    }
    if (search.trim().isNotEmpty) {
      where.add('(m.name LIKE ? OR f.name LIKE ?)');
      args
        ..add('%${search.trim()}%')
        ..add('%${search.trim()}%');
    }
    return db.rawQuery(
      '''SELECT l.*, m.name AS medicine_name, m.strength, m.unit, f.name AS member_name
      FROM medication_logs l JOIN medicines m ON m.id = l.medicine_id
      JOIN family_members f ON f.id = m.member_id WHERE ${where.join(' AND ')}
      ORDER BY l.scheduled_at DESC''',
      args,
    );
  }

  Future<Map<String, Object?>> waterGoal(int memberId) async {
    final db = await database;
    final rows = await db.query(
      'water_goals',
      where: 'member_id = ?',
      whereArgs: [memberId],
      limit: 1,
    );
    return rows.isEmpty
        ? {
            'member_id': memberId,
            'target_ml': 0,
            'reminders_enabled': 0,
            'interval_minutes': 120,
            'wake_time': '08:00',
            'bedtime': '22:00',
          }
        : rows.first;
  }

  Future<void> saveWaterGoal(
    int memberId, {
    required int targetMl,
    required bool remindersEnabled,
    required int intervalMinutes,
    required String wakeTime,
    required String bedtime,
  }) async {
    final db = await database;
    await db.insert('water_goals', {
      'member_id': memberId,
      'target_ml': targetMl,
      'reminders_enabled': remindersEnabled ? 1 : 0,
      'interval_minutes': intervalMinutes,
      'wake_time': wakeTime,
      'bedtime': bedtime,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> addWater(int memberId, int amountMl, {DateTime? at}) async {
    if (amountMl <= 0) {
      throw ArgumentError.value(amountMl, 'amountMl', 'Must be positive');
    }
    final db = await database;
    return db.insert('water_intake_logs', {
      'member_id': memberId,
      'amount_ml': amountMl,
      'consumed_at': (at ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> waterLogs(
    DateTime from,
    DateTime to, {
    int? memberId,
  }) async {
    final db = await database;
    return db.query(
      'water_intake_logs',
      where: memberId == null
          ? 'consumed_at >= ? AND consumed_at < ?'
          : 'consumed_at >= ? AND consumed_at < ? AND member_id = ?',
      whereArgs: memberId == null
          ? [from.toIso8601String(), to.toIso8601String()]
          : [from.toIso8601String(), to.toIso8601String(), memberId],
      orderBy: 'consumed_at DESC',
    );
  }

  Future<void> refillMedicine(
    int medicineId,
    double quantity, {
    String note = '',
    DateTime? purchasedAt,
  }) async {
    if (quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive');
    }
    final db = await database;
    await db.transaction((txn) async {
      final stockRows = await txn.query(
        'medicine_stock',
        columns: ['tracking_enabled'],
        where: 'medicine_id = ?',
        whereArgs: [medicineId],
        limit: 1,
      );
      if (stockRows.isEmpty || stockRows.first['tracking_enabled'] == 0) {
        throw StateError('Stock tracking is turned off for this medicine.');
      }
      await txn.rawUpdate(
        'UPDATE medicine_stock SET current_quantity = current_quantity + ? WHERE medicine_id = ?',
        [quantity, medicineId],
      );
      await txn.insert('refill_history', {
        'medicine_id': medicineId,
        'quantity': quantity,
        'purchased_at': (purchasedAt ?? DateTime.now()).toIso8601String(),
        'note': note,
      });
    });
  }

  Future<List<Map<String, Object?>>> refillHistory(int medicineId) async {
    final db = await database;
    return db.query(
      'refill_history',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
      orderBy: 'purchased_at DESC',
    );
  }

  Future<Map<String, String>> settings() async {
    final db = await database;
    final rows = await db.query('app_settings');
    return {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
  }

  Future<void> saveSetting(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, Object?>> notificationSettings() async {
    final db = await database;
    return (await db.query('notification_settings', where: 'id = 1')).first;
  }

  Future<void> saveNotificationSettings(Map<String, Object?> values) async {
    final db = await database;
    await db.update('notification_settings', values, where: 'id = 1');
  }

  Future<Map<String, Object?>> reportSummary(
    DateTime from,
    DateTime to, {
    int? memberId,
  }) async {
    final db = await database;
    final memberClause = memberId == null ? '' : 'AND m.member_id = ?';
    final args = memberId == null
        ? <Object?>[from.toIso8601String(), to.toIso8601String()]
        : <Object?>[from.toIso8601String(), to.toIso8601String(), memberId];
    final logs = await db.rawQuery(
      '''SELECT l.status, COUNT(*) AS count FROM medication_logs l
      JOIN medicines m ON m.id = l.medicine_id WHERE l.scheduled_at >= ? AND l.scheduled_at < ? $memberClause
      GROUP BY l.status''',
      args,
    );
    final water = await db.rawQuery(
      '''SELECT COALESCE(SUM(amount_ml),0) AS total FROM water_intake_logs
      ${memberId == null ? 'WHERE' : 'WHERE member_id = ? AND'} consumed_at >= ? AND consumed_at < ?''',
      memberId == null
          ? [from.toIso8601String(), to.toIso8601String()]
          : [memberId, from.toIso8601String(), to.toIso8601String()],
    );
    final stock = await db.rawQuery(
      '''SELECT COUNT(*) AS low FROM medicine_stock s JOIN medicines m ON m.id = s.medicine_id
      WHERE m.archived_at IS NULL AND s.tracking_enabled = 1
      AND s.current_quantity <= s.refill_threshold ${memberId == null ? '' : 'AND m.member_id = ?'}''',
      memberId == null ? [] : [memberId],
    );
    return {
      'medication': {
        for (final row in logs) row['status'] as String: row['count'] as int,
      },
      'water_ml': (water.first['total'] as num).toInt(),
      'low_stock': stock.first['low'] as int,
    };
  }

  Future<Map<String, Object?>> exportAll() async {
    final db = await database;
    const tables = [
      'family_members',
      'bmi_measurements',
      'medicines',
      'medicine_schedules',
      'medication_logs',
      'medicine_stock',
      'refill_history',
      'water_goals',
      'water_intake_logs',
      'notification_settings',
      'app_settings',
      'health_feature_settings',
      'health_records',
      'health_suggestions',
    ];
    final result = <String, Object?>{
      'version': schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'tables': <String, Object?>{},
    };
    final data = result['tables'] as Map<String, Object?>;
    for (final table in tables) {
      data[table] = await db.query(table);
    }
    return result;
  }

  Future<void> restoreAll(Map<String, Object?> backup) async {
    final backupVersion = backup['version'];
    if ((backupVersion != 2 &&
            backupVersion != 3 &&
            backupVersion != 4 &&
            backupVersion != 5 &&
            backupVersion != schemaVersion) ||
        backup['tables'] is! Map) {
      throw const FormatException('Unsupported or invalid backup version.');
    }
    final tables = backup['tables'] as Map;
    const required = [
      'family_members',
      'medicines',
      'medicine_schedules',
      'medication_logs',
      'medicine_stock',
      'refill_history',
      'water_goals',
      'water_intake_logs',
      'notification_settings',
      'app_settings',
    ];
    final tablesToRestore = [...required];
    if (backupVersion == 3 ||
        backupVersion == 4 ||
        backupVersion == 5 ||
        backupVersion == schemaVersion) {
      if (tables['bmi_measurements'] is! List) {
        throw const FormatException('Backup is missing bmi_measurements.');
      }
      for (final row in tables['bmi_measurements'] as List) {
        if (row is! Map) {
          throw const FormatException('Invalid row in bmi_measurements.');
        }
      }
      tablesToRestore.add('bmi_measurements');
    }
    if (backupVersion == 4 ||
        backupVersion == 5 ||
        backupVersion == schemaVersion) {
      for (final table in [
        'health_feature_settings',
        'health_records',
        'health_suggestions',
      ]) {
        if (tables[table] is! List) {
          throw FormatException('Backup is missing $table.');
        }
        for (final row in tables[table] as List) {
          if (row is! Map) throw FormatException('Invalid row in $table.');
        }
        tablesToRestore.add(table);
      }
    }
    for (final table in required) {
      if (tables[table] is! List) {
        throw FormatException('Backup is missing $table.');
      }
      for (final row in tables[table] as List) {
        if (row is! Map) throw FormatException('Invalid row in $table.');
      }
    }
    final db = await database;
    await db.transaction((txn) async {
      for (final table in [
        'medication_logs',
        'refill_history',
        'water_intake_logs',
        'bmi_measurements',
        'health_records',
        'health_suggestions',
        'health_feature_settings',
        'medicine_schedules',
        'medicine_stock',
        'medicines',
        'water_goals',
        'family_members',
        'notification_settings',
        'app_settings',
      ]) {
        await txn.delete(table);
      }
      for (final table in tablesToRestore) {
        for (final raw in tables[table] as List) {
          await txn.insert(table, Map<String, Object?>.from(raw as Map));
        }
      }
    });
    await ensureStarterProfile();
  }

  Future<void> deleteAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in [
        'medication_logs',
        'refill_history',
        'water_intake_logs',
        'bmi_measurements',
        'health_records',
        'health_suggestions',
        'health_feature_settings',
        'medicine_schedules',
        'medicine_stock',
        'medicines',
        'water_goals',
        'family_members',
      ]) {
        await txn.delete(table);
      }
      await txn.delete('app_settings', where: "key NOT IN ('theme', 'locale')");
    });
    await ensureStarterProfile();
  }

  static String dateKey(DateTime value) => _dateKey(value);
  static String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
