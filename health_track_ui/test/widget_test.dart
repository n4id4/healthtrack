// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:health_track_ui/l10n/app_localizations.dart';
import 'package:health_track_ui/models/notification_model.dart';
import 'package:health_track_ui/screens/doctor/doctor_notifications_screen.dart';
import 'package:health_track_ui/widgets/doctor_bottom_navbar.dart';

void main() {
  testWidgets(
    'Doctor mobile notifications screen shows reminders and navigation',
    (WidgetTester tester) async {
      final notifications = [
        NotificationModel(
          id: 1,
          userId: 'doctor-1',
          title: 'Podsetnik da imate termin',
          message: 'Ana Anić • 21.08. 09:00',
          type: 'Reminder',
          isRead: false,
          sendEmail: true,
          createdAt: DateTime.now(),
        ),
        NotificationModel(
          id: 2,
          userId: 'doctor-1',
          title: 'Podsetnik da imate termin',
          message: 'Marko Marković • 22.08. 11:30',
          type: 'Reminder',
          isRead: true,
          sendEmail: true,
          createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('bs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DoctorNotificationsScreen(
            notificationsLoader: () async => notifications,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Obavještenja'), findsOneWidget);
      expect(find.byType(DoctorBottomNavBar), findsOneWidget);
      expect(find.textContaining('Podsetnik da imate termin'), findsWidgets);
    },
  );
}
