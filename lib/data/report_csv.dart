import 'package:intl/intl.dart';

/// Builds a shareable, human-readable report without sending data to a server.
String buildReportCsv({
  required DateTime from,
  required DateTime to,
  required String memberName,
  required Map<String, Object?> summary,
  required List<Map<String, Object?>> history,
}) {
  final medication = Map<String, int>.from(summary['medication'] as Map);
  final rows = <List<Object?>>[
    ['Medicine & Health Reminder activity report'],
    ['Period start', DateFormat('yyyy-MM-dd').format(from)],
    [
      'Period end',
      DateFormat('yyyy-MM-dd').format(to.subtract(const Duration(days: 1))),
    ],
    ['Family member', memberName],
    [],
    ['Summary', 'Count'],
    ['Taken doses', medication['taken'] ?? 0],
    ['Missed doses', medication['missed'] ?? 0],
    ['Skipped doses', medication['skipped'] ?? 0],
    ['Snoozed doses', medication['snoozed'] ?? 0],
    ['Water recorded (ml)', summary['water_ml'] ?? 0],
    ['Medicines at or below refill threshold', summary['low_stock'] ?? 0],
    [],
    [
      'Scheduled time',
      'Medicine',
      'Family member',
      'Dose',
      'Actual intake time',
      'Status',
    ],
  ];

  for (final row in history) {
    final scheduled = DateTime.parse(row['scheduled_at'] as String);
    final actual = row['actual_at'] as String?;
    rows.add([
      DateFormat('yyyy-MM-dd HH:mm').format(scheduled),
      row['medicine_name'] ?? '',
      row['member_name'] ?? '',
      '${row['dose']} ${row['unit'] ?? ''}'.trim(),
      actual == null
          ? ''
          : DateFormat('yyyy-MM-dd HH:mm').format(DateTime.parse(actual)),
      row['status'] ?? '',
    ]);
  }

  rows.addAll([
    [],
    [
      'Note',
      'This report summarizes user-entered records. It is not medical advice.',
    ],
  ]);
  return '${rows.map((row) => row.map(_csvCell).join(',')).join('\r\n')}\r\n';
}

String _csvCell(Object? value) {
  var text = value?.toString() ?? '';
  if (RegExp(r'^[\t\r ]*[=+\-@]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}
