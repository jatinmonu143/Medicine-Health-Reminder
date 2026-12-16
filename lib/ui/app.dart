import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../state/providers.dart';
import 'screens/dashboard.dart';
import 'screens/medicines.dart';
import 'screens/profile_tools.dart';
import 'screens/schedule_history.dart';
import 'shared.dart';

class MedicineApp extends ConsumerWidget {
  const MedicineApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(settingsProvider).value ?? const <String, String>{};
    final theme = switch (settings['theme']) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.dark,
    };
    final language = settings['locale'] == 'hi'
        ? const Locale('hi')
        : const Locale('en');
    return MaterialApp(
      title: 'Medicine & Health Reminder',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: theme,
      locale: language,
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AppLockGate(child: RootShell()),
    );
  }
}

class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _initialized = false;
  bool _locked = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final settings =
          ref.read(settingsProvider).value ?? const <String, String>{};
      if (settings['app_lock'] == 'true') setState(() => _locked = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    if (settings.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final lockedSetting = settings.value?['app_lock'] == 'true';
    if (!_initialized) {
      _initialized = true;
      _locked = lockedSetting;
    }
    if (!lockedSetting || !_locked) return widget.child;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 38,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'App locked',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  'Use your device authentication to view your local health information.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _busy ? null : _unlock,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(_busy ? 'Checking…' : 'Unlock'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _unlock() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'Unlock Medicine & Health Reminder',
        persistAcrossBackgrounding: true,
      );
      if (mounted && ok) {
        setState(() => _locked = false);
      } else if (mounted) {
        setState(() => _error = 'Authentication was not completed.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Device authentication failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class RootShell extends ConsumerStatefulWidget {
  const RootShell({super.key});
  @override
  ConsumerState<RootShell> createState() => _RootShellState();
}

class _RootShellState extends ConsumerState<RootShell>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _selectedInitialMember = false;
  Timer? _missedDoseTimer;
  late final List<Widget> _pages = const [
    DashboardPage(),
    MedicinesPage(),
    SchedulePage(),
    HistoryPage(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _missedDoseTimer = Timer.periodic(const Duration(minutes: 1), (_) async {
      final changed = await ref.read(databaseProvider).markOverdue();
      if (mounted && changed > 0) {
        ref.read(refreshProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _missedDoseTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref
          .read(databaseProvider)
          .ensureOccurrences()
          .then((_) => ref.read(notificationServiceProvider).rebuildSchedules())
          .then((_) {
            if (mounted) ref.read(refreshProvider.notifier).refresh();
          });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(familyMembersProvider, (previous, next) {
      next.whenData((members) {
        if (!_selectedInitialMember && members.isNotEmpty) {
          _selectedInitialMember = true;
          ref
              .read(selectedMemberProvider.notifier)
              .select(members.first['id'] as int);
        }
      });
    });
    final labels = [
      S.t(context, 'home'),
      S.t(context, 'medicines'),
      S.t(context, 'schedule'),
      S.t(context, 'history'),
      S.t(context, 'profile'),
    ];
    final icons = [
      Icons.home_rounded,
      Icons.medication_rounded,
      Icons.calendar_month_rounded,
      Icons.history_rounded,
      Icons.person_rounded,
    ];
    final selectedIcons = [
      Icons.home,
      Icons.medication,
      Icons.calendar_month,
      Icons.history,
      Icons.person,
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: List.generate(
          labels.length,
          (index) => NavigationDestination(
            icon: Icon(icons[index]),
            selectedIcon: Icon(selectedIcons[index]),
            label: labels[index],
          ),
        ),
      ),
    );
  }
}
