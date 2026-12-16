import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../state/providers.dart';
import '../../data/report_csv.dart';
import '../shared.dart';
import 'medicines.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(settingsProvider).value ?? const <String, String>{};
    return Scaffold(
      appBar: AppBar(title: Text(S.t(context, 'profile'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary
                                .withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            Icons.health_and_safety_outlined,
                            color: Theme.of(context).colorScheme.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Medicine & Health Reminder',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(S.t(context, 'privateLocalTracking')),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SectionTitle(S.t(context, 'manage')),
                _SettingsTile(
                  icon: Icons.people_alt_outlined,
                  title: S.t(context, 'family'),
                  subtitle: S.t(context, 'localProfilesAssignments'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FamilyMembersPage(),
                    ),
                  ).then((_) => ref.read(refreshProvider.notifier).refresh()),
                ),
                _SettingsTile(
                  icon: Icons.water_drop_outlined,
                  title: S.t(context, 'waterReminder'),
                  subtitle: S.t(context, 'chooseOwnWaterGoal'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const WaterReminderPage(),
                    ),
                  ).then((_) => ref.read(refreshProvider.notifier).refresh()),
                ),
                _SettingsTile(
                  icon: Icons.notifications_none_rounded,
                  title: S.t(context, 'notificationSettings'),
                  subtitle: S.t(context, 'permissionQuietSnoozeSound'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationSettingsPage(),
                    ),
                  ).then((_) => ref.read(refreshProvider.notifier).refresh()),
                ),
                _SettingsTile(
                  icon: Icons.inventory_2_outlined,
                  title: S.t(context, 'refills'),
                  subtitle: S.t(context, 'stockPurchaseHistory'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RefillManagementPage(),
                    ),
                  ).then((_) => ref.read(refreshProvider.notifier).refresh()),
                ),
                _SettingsTile(
                  icon: Icons.query_stats_rounded,
                  title: S.t(context, 'reports'),
                  subtitle: S.t(context, 'recordedActivityWeeklyTrends'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReportsPage()),
                  ),
                ),
                _SettingsTile(
                  icon: Icons.lock_outline_rounded,
                  title: S.t(context, 'backup'),
                  subtitle: S.t(context, 'encryptedBackupRestore'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BackupRestorePage(),
                    ),
                  ),
                ),
                SectionTitle(S.t(context, 'preferences')),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.t(context, 'theme'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: [
                            ButtonSegment(
                              value: 'system',
                              label: Text(S.t(context, 'system')),
                              icon: const Icon(Icons.brightness_auto),
                            ),
                            ButtonSegment(
                              value: 'light',
                              label: Text(S.t(context, 'light')),
                              icon: const Icon(Icons.light_mode_outlined),
                            ),
                            ButtonSegment(
                              value: 'dark',
                              label: Text(S.t(context, 'dark')),
                              icon: const Icon(Icons.dark_mode_outlined),
                            ),
                          ],
                          selected: {settings['theme'] ?? 'dark'},
                          onSelectionChanged: (value) =>
                              _save(ref, 'theme', value.first),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          S.t(context, 'language'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: [
                            ButtonSegment(
                              value: 'en',
                              label: Text(S.t(context, 'english')),
                            ),
                            ButtonSegment(
                              value: 'hi',
                              label: Text(S.t(context, 'hindi')),
                            ),
                          ],
                          selected: {settings['locale'] ?? 'en'},
                          onSelectionChanged: (value) =>
                              _save(ref, 'locale', value.first),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(S.t(context, 'appLock')),
                          subtitle: Text(S.t(context, 'appLockDescription')),
                          value: settings['app_lock'] == 'true',
                          onChanged: (enabled) =>
                              _toggleLock(context, ref, enabled),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            S.t(context, 'privacyNote'),
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    final yes = await confirmAction(
                      context,
                      title: S.t(context, 'deleteAllDataQuestion'),
                      message: S.t(context, 'deleteAllDataExplanation'),
                    );
                    if (!yes) return;
                    await ref
                        .read(notificationServiceProvider)
                        .plugin
                        .cancelAll();
                    await ref.read(databaseProvider).deleteAllData();
                    ref.read(selectedMemberProvider.notifier).select(null);
                    ref.read(refreshProvider.notifier).refresh();
                    if (context.mounted) {
                      showMessage(context, S.t(context, 'appDataDeleted'));
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(S.t(context, 'deleteAllAppData')),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    'Medicine & Health Reminder · ${S.t(context, 'offlineByDesign')}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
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

  Future<void> _save(WidgetRef ref, String key, String value) async {
    await ref.read(databaseProvider).saveSetting(key, value);
    ref.read(refreshProvider.notifier).refresh();
  }

  Future<void> _toggleLock(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    if (!enable) {
      await _save(ref, 'app_lock', 'false');
      return;
    }
    final auth = LocalAuthentication();
    final unlockReason = S.t(context, 'unlockApp');
    try {
      if (!await auth.isDeviceSupported()) {
        if (context.mounted) {
          showMessage(context, S.t(context, 'deviceNoAuthentication'));
        }
        return;
      }
      final ok = await auth.authenticate(
        localizedReason: unlockReason,
        persistAcrossBackgrounding: true,
      );
      if (!ok) {
        if (context.mounted) {
          showMessage(context, S.t(context, 'authenticationNotCompleted'));
        }
        return;
      }
      await _save(ref, 'app_lock', 'true');
    } catch (e) {
      if (context.mounted) {
        showMessage(
          context,
          '${S.t(context, 'deviceAuthenticationUnavailable')}: $e',
        );
      }
    }
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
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
    margin: const EdgeInsets.only(bottom: AppSpacing.cardStack),
    child: ListTile(
      minVerticalPadding: 12,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: Theme.of(context).colorScheme.primary),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class FamilyMembersPage extends ConsumerStatefulWidget {
  const FamilyMembersPage({super.key});
  @override
  ConsumerState<FamilyMembersPage> createState() => _FamilyMembersPageState();
}

class _FamilyMembersPageState extends ConsumerState<FamilyMembersPage> {
  Future<List<Map<String, Object?>>>? _future;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      _future = ref.read(databaseProvider).familyMembers(activeOnly: false);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.t(context, 'family'))),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _openForm().then((_) {
        setState(_load);
        ref.read(refreshProvider.notifier).refresh();
      }),
      icon: const Icon(Icons.person_add_alt_1),
      label: Text(S.t(context, 'addMember')),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: FutureBuilder<List<Map<String, Object?>>>(
            future: _future,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final members = snapshot.data!;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
                children: [
                  Card(
                    color: Theme.of(context).colorScheme.secondaryContainer
                        .withValues(alpha: .4),
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        S.t(context, 'profilesPrivacyNote'),
                        style: const TextStyle(height: 1.35),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...members.map(
                    (member) => Card(
                      margin: const EdgeInsets.only(
                        bottom: AppSpacing.cardStack,
                      ),
                      child: ListTile(
                        leading: avatarFor(
                          member,
                          radius: 22,
                          tint: Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(
                          member['name'] as String,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${member['relationship']}${member['is_active'] == 1 ? '' : ' · ${S.t(context, 'inactive')}'}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) async {
                            if (value == 'edit') {
                              await _openForm(member: member);
                            }
                            if (value == 'active') {
                              await ref
                                  .read(databaseProvider)
                                  .setMemberActive(
                                    member['id'] as int,
                                    member['is_active'] != 1,
                                  );
                              await ref
                                  .read(notificationServiceProvider)
                                  .rebuildSchedules();
                            }
                            if (mounted) {
                              setState(_load);
                              ref.read(refreshProvider.notifier).refresh();
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text(S.t(context, 'editProfile')),
                            ),
                            PopupMenuItem(
                              value: 'active',
                              child: Text(
                                member['is_active'] == 1
                                    ? S.t(context, 'deactivate')
                                    : S.t(context, 'activate'),
                              ),
                            ),
                          ],
                        ),
                        onTap: () => ref
                            .read(selectedMemberProvider.notifier)
                            .select(member['id'] as int),
                      ),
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
  Future<void> _openForm({Map<String, Object?>? member}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FamilyMemberFormPage(member: member)),
    );
  }
}

class FamilyMemberFormPage extends ConsumerStatefulWidget {
  const FamilyMemberFormPage({super.key, this.member});
  final Map<String, Object?>? member;
  @override
  ConsumerState<FamilyMemberFormPage> createState() =>
      _FamilyMemberFormPageState();
}

class _FamilyMemberFormPageState extends ConsumerState<FamilyMemberFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _relationship = TextEditingController();
  final _notes = TextEditingController();
  String? _birthDate;
  String? _photo;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    final m = widget.member;
    if (m != null) {
      _name.text = m['name'] as String;
      _relationship.text = m['relationship'] as String;
      _notes.text = m['notes'] as String;
      _birthDate = m['birth_date'] as String?;
      _photo = m['avatar_path'] as String?;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: isDark
            ? scheme.outline.withValues(alpha: .45)
            : scheme.outlineVariant,
      ),
    );
    InputDecoration fieldDecoration(String label, {bool alignHint = false}) =>
        InputDecoration(
          labelText: label,
          alignLabelWithHint: alignHint,
          enabledBorder: fieldBorder,
          border: fieldBorder,
          focusedBorder: fieldBorder.copyWith(
            borderSide: BorderSide(color: scheme.primary, width: 1.5),
          ),
          errorBorder: fieldBorder.copyWith(
            borderSide: BorderSide(color: scheme.error),
          ),
          focusedErrorBorder: fieldBorder.copyWith(
            borderSide: BorderSide(color: scheme.error, width: 1.5),
          ),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.member == null
              ? S.t(context, 'addFamilyMember')
              : S.t(context, 'editProfile'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: Stack(
                      children: [
                        avatarFor(
                          {
                            'name': _name.text.isEmpty ? 'M' : _name.text,
                            'avatar_path': _photo,
                          },
                          radius: 42,
                          tint: scheme.primary,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: IconButton.filled(
                            onPressed: _pickPhoto,
                            icon: const Icon(
                              Icons.camera_alt_outlined,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: fieldDecoration(S.t(context, 'nameRequired')),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? S.t(context, 'enterName')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _relationship,
                    textCapitalization: TextCapitalization.words,
                    decoration: fieldDecoration(S.t(context, 'relationship')),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: .45),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.cake_outlined,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      title: Text(S.t(context, 'dateOfBirthOptional')),
                      subtitle: Text(
                        _birthDate == null
                            ? S.t(context, 'notSet')
                            : localizedDateFormat(
                                context,
                                'd MMM yyyy',
                              ).format(DateTime.parse(_birthDate!)),
                      ),
                      trailing: IconButton.filledTonal(
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: _birthDate == null
                                ? DateTime(2000)
                                : DateTime.parse(_birthDate!),
                            firstDate: DateTime(1900),
                            lastDate: DateTime.now(),
                          );
                          if (date != null) {
                            setState(
                              () =>
                                  _birthDate = DateFormat('yyyy-MM-dd')
                                      .format(date),
                            );
                          }
                        },
                        tooltip: S.t(context, 'dateOfBirthOptional'),
                        icon: const Icon(Icons.edit_calendar_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notes,
                    maxLines: 3,
                    decoration: fieldDecoration(
                      S.t(context, 'notesOptional'),
                      alignHint: true,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: Text(_busy ? 'Saving…' : S.t(context, 'save')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickPhoto() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1000,
    );
    if (photo != null) {
      final saved = await persistImage(photo.path);
      if (mounted) setState(() => _photo = saved);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(databaseProvider)
          .saveFamilyMember(
            id: widget.member?['id'] as int?,
            name: _name.text,
            relationship: _relationship.text,
            birthDate: _birthDate,
            notes: _notes.text,
            avatarPath: _photo,
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, 'Could not save profile: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class WaterReminderPage extends ConsumerStatefulWidget {
  const WaterReminderPage({super.key});
  @override
  ConsumerState<WaterReminderPage> createState() => _WaterReminderPageState();
}

class _WaterReminderPageState extends ConsumerState<WaterReminderPage> {
  final _goal = TextEditingController();
  bool _enabled = false;
  int _interval = 120;
  TimeOfDay _wake = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _bed = const TimeOfDay(hour: 22, minute: 0);
  bool _loading = true;
  bool _saving = false;
  int? _member;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  Future<void> _load([int? selectedId]) async {
    final members = await ref.read(databaseProvider).familyMembers();
    final id =
        selectedId ??
        ref.read(selectedMemberProvider) ??
        (members.isEmpty ? null : members.first['id'] as int);
    if (id != null) {
      final data = await ref.read(databaseProvider).waterGoal(id);
      if (mounted) {
        setState(() {
          _member = id;
          _goal.text = data['target_ml'] == 0 ? '' : '${data['target_ml']}';
          _enabled = data['reminders_enabled'] == 1;
          _interval = data['interval_minutes'] as int;
          _wake = _clock(data['wake_time'] as String);
          _bed = _clock(data['bedtime'] as String);
          _loading = false;
        });
      }
    } else if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(selectedMemberProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, 'waterReminder')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: MemberPicker(
              includeAll: false,
              compact: true,
              onSelected: (id) {
                if (id != null) _load(id);
              },
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
                    children: [
                      Card(
                        color: Theme.of(context).colorScheme.secondaryContainer
                            .withValues(alpha: .45),
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  S.t(context, 'waterGoalSafetyNote'),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _goal,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: S.t(context, 'dailyWaterTarget'),
                          helperText: S.t(context, 'leaveEmptyTrackOnly'),
                          prefixIcon: const Icon(Icons.flag_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(S.t(context, 'waterReminders')),
                        subtitle: Text(
                          S.t(context, 'independentWaterReminders'),
                        ),
                        value: _enabled,
                        onChanged: (v) => setState(() => _enabled = v),
                      ),
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              title: Text(S.t(context, 'reminderInterval')),
                              subtitle: Text('Every $_interval minutes'),
                              trailing: DropdownButton<int>(
                                value: _interval,
                                items: [30, 60, 90, 120, 180, 240]
                                    .map(
                                      (n) => DropdownMenuItem(
                                        value: n,
                                        child: Text('$n min'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _interval = v ?? _interval),
                              ),
                            ),
                            const Divider(height: 1),
                            _timeTile(
                              S.t(context, 'wakeUpTime'),
                              _wake,
                              (v) => setState(() => _wake = v),
                            ),
                            const Divider(height: 1),
                            _timeTile(
                              S.t(context, 'bedtime'),
                              _bed,
                              (v) => setState(() => _bed = v),
                            ),
                          ],
                        ),
                      ),
                      SectionTitle(S.t(context, 'thisWeek')),
                      _WaterWeekChart(memberId: _member ?? selected ?? 0),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? 'Saving…' : S.t(context, 'save')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _timeTile(
    String title,
    TimeOfDay value,
    ValueChanged<TimeOfDay> onChanged,
  ) => ListTile(
    title: Text(title),
    subtitle: Text(value.format(context)),
    trailing: const Icon(Icons.edit_outlined),
    onTap: () async {
      final next = await showTimePicker(context: context, initialTime: value);
      if (next != null) onChanged(next);
    },
  );
  TimeOfDay _clock(String value) {
    final p = value.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  String _timeString(TimeOfDay v) =>
      '${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}';
  Future<void> _save() async {
    final members = await ref.read(databaseProvider).familyMembers();
    final id =
        _member ??
        ref.read(selectedMemberProvider) ??
        (members.isEmpty
            ? await ref.read(databaseProvider).ensureStarterProfile()
            : members.first['id'] as int);
    if (!mounted) return;
    final target = _goal.text.trim().isEmpty
        ? 0
        : int.tryParse(_goal.text.trim());
    if (target == null || target < 0) {
      showMessage(context, S.t(context, 'wholeNumberMl'));
      return;
    }
    if (_enabled &&
        _wake.hour * 60 + _wake.minute >= _bed.hour * 60 + _bed.minute) {
      showMessage(context, S.t(context, 'bedtimeAfterWake'));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(databaseProvider)
          .saveWaterGoal(
            id,
            targetMl: target,
            remindersEnabled: _enabled,
            intervalMinutes: _interval,
            wakeTime: _timeString(_wake),
            bedtime: _timeString(_bed),
          );
      await ref.read(notificationServiceProvider).rebuildSchedules();
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) {
        final message = S.t(
          context,
          _enabled ? 'waterGoalSaved' : 'waterTrackingSaved',
        );
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.pop(context);
        messenger?.showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Could not save water settings: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _WaterWeekChart extends ConsumerWidget {
  const _WaterWeekChart({required this.memberId});
  final int memberId;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: ref
            .read(databaseProvider)
            .waterLogs(
              DateTime.now().subtract(const Duration(days: 6)),
              DateTime.now().add(const Duration(days: 1)),
              memberId: memberId,
            ),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(22),
                child: LinearProgressIndicator(),
              ),
            );
          }
          final rows = snapshot.data!;
          final now = DateTime.now();
          final daily = List<int>.generate(7, (index) {
            final day = DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(Duration(days: 6 - index));
            return rows
                .where((r) {
                  final d = DateTime.parse(r['consumed_at'] as String);
                  return d.year == day.year &&
                      d.month == day.month &&
                      d.day == day.day;
                })
                .fold<int>(0, (s, r) => s + (r['amount_ml'] as int));
          });
          final max = daily.fold<int>(300, (m, v) => v > m ? v : m);
          return Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(
                  7,
                  (i) => Expanded(
                    child: Column(
                      children: [
                        Text(
                          daily[i] == 0 ? '' : '${daily[i]}',
                          style: const TextStyle(fontSize: 9),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 78,
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 20,
                            height: daily[i] == 0 ? 4 : daily[i] / max * 68,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          localizedDateFormat(context, 'E')
                              .format(
                                DateTime.now().subtract(Duration(days: 6 - i)),
                              )
                              .substring(0, 1),
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class NotificationSettingsPage extends ConsumerStatefulWidget {
  const NotificationSettingsPage({super.key});
  @override
  ConsumerState<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState
    extends ConsumerState<NotificationSettingsPage> {
  bool _enabled = false;
  bool _sound = true;
  bool _vibration = true;
  int _snooze = 10;
  int _repeat = 0;
  TimeOfDay _quietStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _quietEnd = const TimeOfDay(hour: 7, minute: 0);
  bool _loading = true;
  bool _saving = false;
  String? _permissionMessage;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await ref.read(databaseProvider).notificationSettings();
    final permissionMessage = s['enabled'] == 1
        ? await ref.read(notificationServiceProvider).schedulingNotice()
        : null;
    if (mounted) {
      setState(() {
        _enabled = s['enabled'] == 1;
        _sound = s['sound_enabled'] == 1;
        _vibration = s['vibration_enabled'] == 1;
        _snooze = s['snooze_minutes'] as int;
        _repeat = s['repeat_minutes'] as int;
        _quietStart = _clock(s['quiet_start'] as String);
        _quietEnd = _clock(s['quiet_end'] as String);
        _permissionMessage = permissionMessage;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.t(context, 'notificationSettings'))),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Card(
                      color: Theme.of(context).colorScheme.secondaryContainer
                          .withValues(alpha: .4),
                      child: Padding(
                        padding: EdgeInsets.all(15),
                        child: Text(
                          S.t(context, 'androidReminderNote'),
                          style: const TextStyle(height: 1.4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(S.t(context, 'medicationReminders')),
                      subtitle: Text(
                        S.t(context, 'scheduledMedicineNotifications'),
                      ),
                      value: _enabled,
                      onChanged: _toggle,
                    ),
                    if (_permissionMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.cardStack,
                        ),
                        child: Text(
                          S.t(context, _permissionMessage!),
                          style: TextStyle(
                            color:
                                Theme.of(context).brightness == Brightness.light
                                ? const Color(0xFF9C4E27)
                                : neonCoral,
                          ),
                        ),
                      ),
                    Card(
                      child: Column(
                        children: [
                          _timeTile(
                            S.t(context, 'quietHoursStart'),
                            _quietStart,
                            (v) => setState(() => _quietStart = v),
                          ),
                          const Divider(height: 1),
                          _timeTile(
                            S.t(context, 'quietHoursEnd'),
                            _quietEnd,
                            (v) => setState(() => _quietEnd = v),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            title: Text(S.t(context, 'snoozeDuration')),
                            trailing: DropdownButton<int>(
                              value: _snooze,
                              items: [5, 10, 15, 30, 60]
                                  .map(
                                    (n) => DropdownMenuItem(
                                      value: n,
                                      child: Text('$n minutes'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _snooze = v ?? _snooze),
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            title: Text(S.t(context, 'repeatIfUpcoming')),
                            subtitle: Text(
                              S.t(context, 'oneFollowUpNotification'),
                            ),
                            trailing: DropdownButton<int>(
                              value: _repeat,
                              items: const [0, 10, 20, 30, 60]
                                  .map(
                                    (n) => DropdownMenuItem(
                                      value: n,
                                      child: Text(
                                        n == 0 ? S.t(context, 'off') : '$n min',
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _repeat = v ?? 0),
                            ),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            title: Text(S.t(context, 'sound')),
                            value: _sound,
                            onChanged: (v) => setState(() => _sound = v),
                          ),
                          SwitchListTile(
                            title: Text(S.t(context, 'vibration')),
                            value: _vibration,
                            onChanged: (v) => setState(() => _vibration = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(
                        _saving ? S.t(context, 'saving') : S.t(context, 'save'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
  );
  Widget _timeTile(
    String title,
    TimeOfDay time,
    ValueChanged<TimeOfDay> onChanged,
  ) => ListTile(
    title: Text(title),
    subtitle: Text(time.format(context)),
    trailing: const Icon(Icons.edit_outlined),
    onTap: () async {
      final value = await showTimePicker(context: context, initialTime: time);
      if (value != null) onChanged(value);
    },
  );
  TimeOfDay _clock(String raw) {
    final s = raw.split(':');
    return TimeOfDay(hour: int.parse(s[0]), minute: int.parse(s[1]));
  }

  String _formatClock(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  Future<void> _toggle(bool value) async {
    if (!value) {
      setState(() {
        _enabled = false;
        _permissionMessage = null;
      });
      return;
    }
    final result = await ref
        .read(notificationServiceProvider)
        .requestPermissions();
    if (!mounted) return;
    if (!result.notifications) {
      setState(() {
        _enabled = false;
        _permissionMessage = 'notificationsDeniedNotice';
      });
      return;
    }
    setState(() {
      _enabled = true;
      _permissionMessage = result.exact ? null : 'exactAlarmApproxNotice';
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(databaseProvider).saveNotificationSettings({
        'enabled': _enabled ? 1 : 0,
        'quiet_start': _formatClock(_quietStart),
        'quiet_end': _formatClock(_quietEnd),
        'snooze_minutes': _snooze,
        'repeat_minutes': _repeat,
        'sound_enabled': _sound ? 1 : 0,
        'vibration_enabled': _vibration ? 1 : 0,
      });
      await ref.read(notificationServiceProvider).rebuildSchedules();
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) {
        final issue = ref.read(notificationServiceProvider).lastSchedulingIssue;
        final message = S.t(
          context,
          issue ??
              (_enabled
                  ? 'remindersScheduledNotice'
                  : 'remindersDisabledSaved'),
        );
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.pop(context);
        messenger?.showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (mounted) {
        showMessage(context, 'Could not save notification settings: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});
  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  String _period = 'weekly';
  DateTime _focus = DateTime.now();
  @override
  Widget build(BuildContext context) {
    final refresh = ref.watch(refreshProvider);
    final waterRefresh = ref.watch(waterIntakeRefreshProvider);
    final member = ref.watch(selectedMemberProvider);
    final focus = DateTime(_focus.year, _focus.month, _focus.day);
    final from = _period == 'monthly'
        ? DateTime(focus.year, focus.month)
        : _period == 'daily'
        ? focus
        : DateTime(
            focus.year,
            focus.month,
            focus.day,
          ).subtract(Duration(days: focus.weekday - 1));
    final to = _period == 'monthly'
        ? DateTime(focus.year, focus.month + 1)
        : _period == 'daily'
        ? from.add(const Duration(days: 1))
        : from.add(const Duration(days: 7));
    final summary = ref
        .read(databaseProvider)
        .reportSummary(from, to, memberId: member);
    final history = ref
        .read(databaseProvider)
        .history(from: from, to: to, memberId: member);
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, 'reports')),
        actions: [
          IconButton(
            onPressed: () => _exportReport(from, to, member),
            tooltip: S.t(context, 'exportReport'),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          const Padding(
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
                const SizedBox(height: 14),
                Row(
                  children: [
                    IconButton(
                      tooltip: S.t(context, 'previousPeriod'),
                      onPressed: () => setState(() => _focus = _movePeriod(-1)),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Semantics(
                        label: S.t(context, 'reportPeriod'),
                        child: Text(
                          _rangeLabel(from, to),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: S.t(context, 'nextPeriod'),
                      onPressed: () => setState(() => _focus = _movePeriod(1)),
                      icon: const Icon(Icons.chevron_right),
                    ),
                    IconButton(
                      tooltip: S.t(context, 'chooseDate'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _focus,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null && mounted) {
                          setState(() => _focus = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_month_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FutureBuilder<Map<String, Object?>>(
                  key: ValueKey(
                    'summary-$refresh-$waterRefresh-$member-$_period',
                  ),
                  future: summary,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(22),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final map = Map<String, int>.from(
                      snapshot.data!['medication'] as Map,
                    );
                    final taken = map['taken'] ?? 0;
                    final missed = map['missed'] ?? 0;
                    final skipped = map['skipped'] ?? 0;
                    final snoozed = map['snoozed'] ?? 0;
                    final expected = taken + missed + skipped + snoozed;
                    final adherence = expected == 0
                        ? 0
                        : (taken * 100 / expected).round();
                    final water = snapshot.data!['water_ml'] as int;
                    final low = snapshot.data!['low_stock'] as int;
                    return Column(
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 72,
                                  height: 72,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      CircularProgressIndicator(
                                        value: adherence / 100,
                                        strokeWidth: 7,
                                        backgroundColor: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: .14),
                                        valueColor: AlwaysStoppedAnimation(
                                          Theme.of(context).colorScheme.primary,
                                        ),
                                      ),
                                      Text(
                                        '$adherence%',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        S.t(context, 'medicationAdherence'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$taken taken from $expected recorded doses',
                                        style: TextStyle(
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
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _ReportMetric(
                                icon: Icons.check_circle_outline,
                                title: S.t(context, 'completed'),
                                value: '$taken',
                                tint:
                                    Theme.of(context).brightness ==
                                        Brightness.light
                                    ? brand
                                    : neonMint,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: _ReportMetric(
                                icon: Icons.error_outline,
                                title: S.t(context, 'missed'),
                                value: '$missed',
                                tint:
                                    Theme.of(context).brightness ==
                                        Brightness.light
                                    ? const Color(0xFFC24750)
                                    : neonCoral,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: _ReportMetric(
                                icon: Icons.water_drop_outlined,
                                title: S.t(context, 'waterRecorded'),
                                value: '$water ml',
                                tint:
                                    Theme.of(context).brightness ==
                                        Brightness.light
                                    ? brand
                                    : neonAqua,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: _ReportMetric(
                                icon: Icons.inventory_2_outlined,
                                title: S.t(context, 'lowStock'),
                                value: '$low',
                                tint:
                                    Theme.of(context).brightness ==
                                        Brightness.light
                                    ? const Color(0xFF9A7423)
                                    : neonAmber,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                SectionTitle(
                  _period == 'daily'
                      ? localizedDateFormat(
                          context,
                          'EEEE, d MMMM',
                        ).format(from)
                      : S.t(
                          context,
                          _period == 'monthly' ? 'thisMonth' : 'thisWeek',
                        ),
                ),
                FutureBuilder<List<Map<String, Object?>>>(
                  key: ValueKey(
                    'chart-$refresh-$waterRefresh-$member-$_period',
                  ),
                  future: history,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: LinearProgressIndicator(),
                        ),
                      );
                    }
                    if (_period != 'weekly') {
                      final data = snapshot.data!;
                      final m = <String, int>{};
                      for (final row in data) {
                        final s = row['status'] as String;
                        m[s] = (m[s] ?? 0) + 1;
                      }
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: ['taken', 'missed', 'skipped', 'snoozed']
                                .map((status) {
                                  final value = m[status] ?? 0;
                                  final isLight =
                                      Theme.of(context).brightness ==
                                      Brightness.light;
                                  final colors = {
                                    'taken': isLight ? brand : neonMint,
                                    'missed': isLight
                                        ? const Color(0xFFC24750)
                                        : neonCoral,
                                    'skipped': isLight
                                        ? const Color(0xFF9A7423)
                                        : neonAmber,
                                    'snoozed': isLight
                                        ? const Color(0xFF4773B9)
                                        : neonAqua,
                                  };
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 68,
                                          child: StatusBadge(status),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: LinearProgressIndicator(
                                            value: data.isEmpty
                                                ? 0
                                                : value / data.length,
                                            minHeight: 8,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            color: colors[status],
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          '$value',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                })
                                .toList(),
                          ),
                        ),
                      );
                    }
                    final logs = snapshot.data!;
                    final days = List.generate(
                      7,
                      (i) => from.add(Duration(days: i)),
                    );
                    final totals = days
                        .map(
                          (day) => logs.where((e) {
                            final d = DateTime.parse(
                              e['scheduled_at'] as String,
                            );
                            return d.year == day.year &&
                                d.month == day.month &&
                                d.day == day.day &&
                                e['status'] != 'upcoming';
                          }).length,
                        )
                        .toList();
                    final max = totals.fold<int>(1, (m, v) => v > m ? v : m);
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 18, 12, 13),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: List.generate(
                            7,
                            (i) => Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '${totals[i]}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    height: 98,
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      width: 22,
                                      height: totals[i] == 0
                                          ? 4
                                          : totals[i] / max * 82,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    localizedDateFormat(
                                      context,
                                      'E',
                                    ).format(days[i]).substring(0, 1),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      S.t(context, 'reportDisclaimer'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.4,
                        fontSize: 12,
                      ),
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

  DateTime _movePeriod(int delta) {
    if (_period == 'daily') return _focus.add(Duration(days: delta));
    if (_period == 'monthly') {
      return DateTime(_focus.year, _focus.month + delta, 1);
    }
    return _focus.add(Duration(days: delta * 7));
  }

  String _rangeLabel(DateTime from, DateTime to) {
    if (_period == 'daily') {
      return localizedDateFormat(context, 'EEE, d MMM yyyy').format(from);
    }
    if (_period == 'monthly') {
      return localizedDateFormat(context, 'MMMM yyyy').format(from);
    }
    return '${localizedDateFormat(context, 'd MMM').format(from)} – ${localizedDateFormat(context, 'd MMM yyyy').format(to.subtract(const Duration(days: 1)))}';
  }

  Future<void> _exportReport(DateTime from, DateTime to, int? memberId) async {
    final allMembersLabel = S.t(context, 'allMembersLabel');
    final familyLabel = S.t(context, 'family');
    final reportSubject = S.t(context, 'healthActivityReport');
    final db = ref.read(databaseProvider);
    final summary = await db.reportSummary(from, to, memberId: memberId);
    final rows = await db.history(from: from, to: to, memberId: memberId);
    final members = await db.familyMembers(activeOnly: false);
    final memberName = memberId == null
        ? allMembersLabel
        : members.firstWhere(
                (member) => member['id'] == memberId,
                orElse: () => {'name': familyLabel},
              )['name']
              as String;
    final csv = buildReportCsv(
      from: from,
      to: to,
      memberName: memberName,
      summary: summary,
      history: rows,
    );
    final directory = await getTemporaryDirectory();
    final file = File(
      p.join(
        directory.path,
        'health-report-${DateTime.now().millisecondsSinceEpoch}.csv',
      ),
    );
    await file.writeAsString(csv, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: reportSubject),
    );
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.icon,
    required this.title,
    required this.value,
    required this.tint,
  });
  final IconData icon;
  final String title;
  final String value;
  final Color tint;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tint),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            title,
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

class BackupRestorePage extends ConsumerStatefulWidget {
  const BackupRestorePage({super.key});
  @override
  ConsumerState<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends ConsumerState<BackupRestorePage> {
  bool _working = false;
  static const _iterations = 150000;
  final _cipher = AesGcm.with256bits();
  final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.t(context, 'backup'))),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(17),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.enhanced_encryption_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        S.t(context, 'backupTitle'),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        S.t(context, 'backupDescription'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _working ? null : _export,
                icon: const Icon(Icons.lock_outline),
                label: Text(
                  _working
                      ? S.t(context, 'working')
                      : S.t(context, 'createEncryptedBackup'),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _working ? null : _restore,
                icon: const Icon(Icons.restore),
                label: Text(S.t(context, 'restoreFromBackup')),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    S.t(context, 'restoreDescription'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.35,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<String?> _passwordDialog({
    required String title,
    required String button,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: InputDecoration(
            labelText: S.t(context, 'backupPassword'),
            helperText: S.t(context, 'backupPasswordHelp'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(S.t(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(button),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }

  Future<Map<String, Object?>> _dataWithMedia() async {
    final data = await ref.read(databaseProvider).exportAll();
    final tables = data['tables'] as Map<String, Object?>;
    final media = <Map<String, Object?>>[];
    for (final table in ['family_members', 'medicines', 'health_records']) {
      final rows = (tables[table] as List?) ?? const [];
      final column = switch (table) {
        'family_members' => 'avatar_path',
        'medicines' => 'photo_path',
        _ => 'attachment_path',
      };
      for (final raw in rows) {
        final row = Map<String, Object?>.from(raw as Map);
        final path = row[column] as String?;
        if (path == null || !File(path).existsSync()) continue;
        media.add({
          'path': path,
          'name': p.basename(path),
          'bytes': base64Encode(await File(path).readAsBytes()),
        });
      }
    }
    data['media'] = media;
    return data;
  }

  Future<void> _export() async {
    final backupShareSubject = S.t(context, 'backupShareSubject');
    final password = await _passwordDialog(
      title: S.t(context, 'protectBackup'),
      button: S.t(context, 'createBackup'),
    );
    if (password == null) return;
    if (password.length < 8) {
      if (mounted) {
        showMessage(context, S.t(context, 'backupPasswordMin'));
      }
      return;
    }
    setState(() => _working = true);
    try {
      final salt = _randomBytes(16);
      final nonce = _randomBytes(12);
      final key = await _kdf.deriveKeyFromPassword(
        password: password,
        nonce: salt,
      );
      final plain = utf8.encode(jsonEncode(await _dataWithMedia()));
      final box = await _cipher.encrypt(plain, secretKey: key, nonce: nonce);
      final envelope = jsonEncode({
        'format': 'mhr-backup',
        'version': 1,
        'kdf': 'PBKDF2-HMAC-SHA256',
        'iterations': _iterations,
        'cipher': 'AES-256-GCM',
        'salt': base64Encode(salt),
        'nonce': base64Encode(box.nonce),
        'mac': base64Encode(box.mac.bytes),
        'data': base64Encode(box.cipherText),
      });
      final directory = await getTemporaryDirectory();
      final file = File(
        p.join(
          directory.path,
          'medicine-health-backup-${DateTime.now().toIso8601String().replaceAll(':', '-')}.mhrb',
        ),
      );
      await file.writeAsString(envelope, flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: backupShareSubject),
      );
      if (mounted) {
        showMessage(context, S.t(context, 'backupReady'));
      }
    } catch (e) {
      if (mounted) {
        showMessage(context, '${S.t(context, 'backupCreateError')}: $e');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restore() async {
    final unsupportedBackupMessage = S.t(context, 'unsupportedBackup');
    final unlockTitle = S.t(context, 'unlockBackup');
    final continueLabel = S.t(context, 'continue');
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mhrb'],
    );
    if (picked.isEmpty) return;
    final bytes = await picked.first.readAsBytes();
    final password = await _passwordDialog(
      title: unlockTitle,
      button: continueLabel,
    );
    if (password == null || password.isEmpty) return;
    setState(() => _working = true);
    try {
      final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (envelope['format'] != 'mhr-backup' ||
          envelope['version'] != 1 ||
          envelope['cipher'] != 'AES-256-GCM') {
        throw const FormatException('unsupportedBackup');
      }
      final salt = base64Decode(envelope['salt'] as String);
      final nonce = base64Decode(envelope['nonce'] as String);
      final mac = Mac(base64Decode(envelope['mac'] as String));
      final key = await _kdf.deriveKeyFromPassword(
        password: password,
        nonce: salt,
      );
      final plain = await _cipher.decrypt(
        SecretBox(
          base64Decode(envelope['data'] as String),
          nonce: nonce,
          mac: mac,
        ),
        secretKey: key,
      );
      final data = Map<String, Object?>.from(
        jsonDecode(utf8.decode(plain)) as Map,
      );
      await _restoreMedia(data);
      if (!mounted) return;
      final okay = await confirmAction(
        context,
        title: S.t(context, 'replaceAppDataQuestion'),
        message: S.t(context, 'replaceAppDataDescription'),
        confirm: S.t(context, 'restoreBackup'),
      );
      if (!okay) return;
      await ref.read(databaseProvider).restoreAll(data);
      await ref.read(notificationServiceProvider).rebuildSchedules();
      ref.read(refreshProvider.notifier).refresh();
      if (mounted) {
        showMessage(context, S.t(context, 'backupRestored'));
      }
    } on SecretBoxAuthenticationError {
      if (mounted) {
        showMessage(context, S.t(context, 'backupPasswordOrCorruption'));
      }
    } catch (e) {
      if (mounted) {
        final message = e is FormatException && e.message == 'unsupportedBackup'
            ? unsupportedBackupMessage
            : '${S.t(context, 'backupRestoreError')}: $e';
        showMessage(context, message);
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restoreMedia(Map<String, Object?> data) async {
    final rawMedia = data.remove('media');
    if (rawMedia is! List) return;
    final directory = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(directory.path, 'app_media'));
    await mediaDir.create(recursive: true);
    final replacements = <String, String>{};
    for (final raw in rawMedia) {
      if (raw is! Map) continue;
      final oldPath = raw['path'] as String?;
      final name = p.basename(raw['name'] as String? ?? 'restored-file');
      final content = raw['bytes'] as String?;
      if (oldPath == null || content == null) continue;
      final target = File(
        p.join(mediaDir.path, '${DateTime.now().microsecondsSinceEpoch}-$name'),
      );
      await target.writeAsBytes(base64Decode(content), flush: true);
      replacements[oldPath] = target.path;
    }
    final tables = data['tables'] as Map?;
    if (tables == null) return;
    for (final entry in [
      ('family_members', 'avatar_path'),
      ('medicines', 'photo_path'),
      ('health_records', 'attachment_path'),
    ]) {
      final rows = tables[entry.$1] as List? ?? [];
      for (var index = 0; index < rows.length; index++) {
        final row = Map<String, Object?>.from(rows[index] as Map);
        final old = row[entry.$2] as String?;
        if (old != null && replacements.containsKey(old)) {
          row[entry.$2] = replacements[old];
        }
        rows[index] = row;
      }
    }
  }
}
