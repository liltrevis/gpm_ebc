import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/core/theme.dart';
import 'package:gpm_ebc/screens/delay_confirmation_screen.dart';
import 'package:gpm_ebc/screens/periodic_reminders_screen.dart';
import 'package:gpm_ebc/screens/utils_notifications_screen.dart';

Future<void> _push(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) => ElevatedButton(
        onPressed: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)),
        child: const Text('open'),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Confirmation des délais a un bouton retour', (tester) async {
    await _push(tester, const DelayConfirmationScreen());
    expect(find.byType(BackButton), findsWidgets);
  });

  testWidgets('Rappels activités a un bouton retour', (tester) async {
    await _push(tester, const PeriodicRemindersScreen());
    expect(find.byType(BackButton), findsWidgets);
  });

  testWidgets('Autres notifications a un bouton retour', (tester) async {
    await _push(tester, const UtilsNotificationsScreen());
    expect(find.byType(BackButton), findsWidgets);
  });

  testWidgets('Le bouton retour fait revenir en arrière', (tester) async {
    await _push(tester, const DelayConfirmationScreen());
    expect(find.text('Confirmation des délais'), findsOneWidget);
    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });
}
