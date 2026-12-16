import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/app_database.dart';
import 'services/notification_service.dart';
import 'state/providers.dart';
import 'ui/app.dart';
import 'ui/shared.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StartupGate());
}

class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  Future<_AppServices>? _startup;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    final startup = _initialize();
    setState(() {
      _startup = startup;
    });
  }

  Future<_AppServices> _initialize() async {
    await initializeDateFormatting('hi');
    final database = AppDatabase();
    await database.database;
    await database.ensureOccurrences();
    return _AppServices(database, NotificationService(database));
  }

  void _retry() => _start();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Medicine & Health Reminder',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: ThemeMode.dark,
    home: _startup == null
        ? _StartupScreen(error: null, onRetry: _retry)
        : FutureBuilder<_AppServices>(
            future: _startup,
            builder: (context, snapshot) {
              final services = snapshot.data;
              if (services != null) {
                return ProviderScope(
                  overrides: [
                    databaseProvider.overrideWithValue(services.database),
                    notificationServiceProvider.overrideWithValue(
                      services.notifications,
                    ),
                  ],
                  child: _InitializedApp(services: services),
                );
              }
              return _StartupScreen(
                error: snapshot.hasError ? snapshot.error.toString() : null,
                onRetry: _retry,
              );
            },
          ),
  );
}

class _AppServices {
  const _AppServices(this.database, this.notifications);
  final AppDatabase database;
  final NotificationService notifications;
}

class _InitializedApp extends StatefulWidget {
  const _InitializedApp({required this.services});
  final _AppServices services;

  @override
  State<_InitializedApp> createState() => _InitializedAppState();
}

class _InitializedAppState extends State<_InitializedApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeReminders());
  }

  Future<void> _initializeReminders() async {
    try {
      final database = widget.services.database;
      final notifications = widget.services.notifications;
      await notifications.initialize(
        actionHandler: (action, payload) =>
            _handleNotificationAction(database, notifications, action, payload),
      );
      await notifications.rebuildSchedules();
    } catch (_) {
      // Reminder setup can fail independently; the app UI should still open.
    }
  }

  @override
  Widget build(BuildContext context) => const MedicineApp();
}

Future<void> _handleNotificationAction(
  AppDatabase database,
  NotificationService notifications,
  String action,
  String? payload,
) async {
  if (payload == null) return;
  Map<String, Object?> data;
  try {
    data = Map<String, Object?>.from(jsonDecode(payload) as Map);
  } catch (_) {
    return;
  }
  final logId = data['logId'] as int?;
  if (logId == null) return;
  if (action == 'taken') {
    await database.updateMedicationStatus(logId, 'taken');
    await notifications.cancelForLog(logId);
    await notifications.rebuildSchedules();
  } else if (action == 'snooze') {
    final prefs = await database.notificationSettings();
    final minutes = prefs['snooze_minutes'] as int? ?? 10;
    final entry = await database.logDetails(logId);
    final updated = await database.updateMedicationStatus(
      logId,
      'snoozed',
      snoozeMinutes: minutes,
    );
    if (entry != null && updated) {
      await notifications.scheduleSnooze(entry, minutes);
    }
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen({required this.error, required this.onRetry});
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: neonMint.withValues(alpha: .14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.medication_outlined,
                    color: neonMint,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Medicine & Health Reminder',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontFamily: 'TiltNeon',
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (error == null) ...[
                  Text(
                    'Preparing your reminders…',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const CircularProgressIndicator(),
                ] else ...[
                  Text(
                    'The app could not finish starting.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
