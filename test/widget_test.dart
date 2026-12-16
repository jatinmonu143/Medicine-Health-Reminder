import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:material_ui/material_ui.dart' hide GlobalMaterialLocalizations;
import 'package:medicine_health_reminder/ui/shared.dart';

void main() {
  testWidgets('medication status badge uses the translated status label', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: StatusBadge('taken'))),
    );
    expect(find.text('Taken'), findsOneWidget);
    expect(find.text('Upcoming'), findsNothing);
  });

  testWidgets('first-run setup and reminder status have Hindi translations', (
    tester,
  ) async {
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('hi'),
        delegates: const [GlobalWidgetsLocalizations.delegate],
        child: Builder(
          builder: (context) => Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                Text(S.t(context, 'setupTitle')),
                Text(S.t(context, 'remindersOffNotice')),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('अपनी पहली दिनचर्या सेट करें'), findsOneWidget);
    expect(
      find.text('दवा रिमाइंडर बंद हैं। इन्हें चालू करने के लिए सेटिंग खोलें।'),
      findsOneWidget,
    );
  });
}
