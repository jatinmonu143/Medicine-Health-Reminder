import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_database.dart';
import '../services/notification_service.dart';

final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('AppDatabase must be provided at startup.'),
);
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => throw UnimplementedError(
    'NotificationService must be provided at startup.',
  ),
);

class RefreshCounter extends Notifier<int> {
  @override
  int build() => 0;
  void refresh() => state++;
}

final refreshProvider = NotifierProvider<RefreshCounter, int>(
  RefreshCounter.new,
);

final waterIntakeRefreshProvider = NotifierProvider<RefreshCounter, int>(
  RefreshCounter.new,
);

class SelectedMember extends Notifier<int?> {
  @override
  int? build() => null;
  void select(int? id) => state = id;
}

final selectedMemberProvider = NotifierProvider<SelectedMember, int?>(
  SelectedMember.new,
);

final settingsProvider = FutureProvider<Map<String, String>>((ref) async {
  ref.watch(refreshProvider);
  return ref.watch(databaseProvider).settings();
});

final familyMembersProvider = FutureProvider<List<Map<String, Object?>>>((
  ref,
) async {
  ref.watch(refreshProvider);
  return ref.watch(databaseProvider).familyMembers();
});

final medicinesProvider = FutureProvider<List<Map<String, Object?>>>((
  ref,
) async {
  ref.watch(refreshProvider);
  final memberId = ref.watch(selectedMemberProvider);
  return ref.watch(databaseProvider).medicines(memberId: memberId);
});

final dailyScheduleProvider =
    FutureProvider.family<List<Map<String, Object?>>, DateTime>((
      ref,
      day,
    ) async {
      ref.watch(refreshProvider);
      final db = ref.watch(databaseProvider);
      await db.ensureOccurrences(daysBack: 14, daysAhead: 21);
      return db.scheduleForDay(
        day,
        memberId: ref.watch(selectedMemberProvider),
      );
    });
