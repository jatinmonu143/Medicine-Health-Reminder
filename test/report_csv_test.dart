import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_health_reminder/data/report_csv.dart';

void main() {
  test('report CSV includes summary, filtered detail and safe text cells', () {
    final csv = buildReportCsv(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 8),
      memberName: '=SUM(1,1)',
      summary: {
        'medication': {'taken': 2, 'missed': 1},
        'water_ml': 1250,
        'low_stock': 1,
      },
      history: [
        {
          'scheduled_at': '2026-12-01T08:00:00.000',
          'medicine_name': 'Vitamin, daily',
          'member_name': 'Me',
          'dose': 1.0,
          'unit': 'tablet',
          'actual_at': '2026-12-01T08:07:00.000',
          'status': 'taken',
        },
      ],
    );

    expect(csv, contains('"Taken doses","2"'));
    expect(csv, contains('"Water recorded (ml)","1250"'));
    expect(csv, contains('"\'=SUM(1,1)"'));
    expect(csv, contains('"Vitamin, daily"'));
    expect(csv, contains('"2026-12-01 08:07"'));
    expect(
      csv,
      contains(
        '"This report summarizes user-entered records. It is not medical advice."',
      ),
    );
  });
}
