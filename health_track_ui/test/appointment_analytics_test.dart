import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/screens/doctor/appointment_analytics_screen.dart';
import 'package:health_track_ui/services/appointment_analytics_service.dart';
import 'package:health_track_ui/utils/appointment_analytics_exporter.dart';

class FakeAnalyticsService extends AppointmentAnalyticsService {
  bool fail = false;
  DateTime? from;
  DateTime? to;

  @override
  Future<AppointmentAnalytics> getAnalytics(DateTime from, DateTime to) async {
    this.from = from;
    this.to = to;
    if (fail) throw Exception('Greška mreže');
    return AppointmentAnalytics('Kardiologija', [
      AppointmentAnalyticsItem(DateTime(2026, 12, 7, 10), 'Scheduled'),
      AppointmentAnalyticsItem(DateTime(2026, 12, 7, 11), 'Otkazan'),
      AppointmentAnalyticsItem(DateTime(2026, 12, 8, 12), 'Obavljeno'),
    ]);
  }
}

void main() {
  test('normalizes known statuses and groups unknown values', () {
    expect(appointmentStatus('Cancelled'), 'Otkazano');
    expect(appointmentStatus('Otkazan'), 'Otkazano');
    expect(appointmentStatus('Completed'), 'Obavljeno');
    expect(appointmentStatus('unexpected'), 'Ostalo');
  });

  testWidgets('renders totals and weekday filter on a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = FakeAnalyticsService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppointmentAnalyticsScreen(service: service)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Odjel: Kardiologija'), findsOneWidget);
    expect(find.text('Ukupno termina: 3'), findsOneWidget);
    expect(find.byType(StatusChart), findsOneWidget);
    expect(find.byType(WeekdayChart), findsOneWidget);
    final pie = find.descendant(
      of: find.byType(StatusChart),
      matching: find.byType(CustomPaint),
    );
    expect(tester.getSize(pie).height, greaterThan(0));
    expect(tester.getSize(pie).width, greaterThan(0));
    expect(
      pie,
      paints
        ..arc(color: statusColors[0], useCenter: true)
        ..arc(color: statusColors[1], useCenter: true)
        ..arc(color: statusColors[2], useCenter: true),
    );
    expect(service.to!.difference(service.from!).inHours, greaterThan(0));
    await tester.tap(find.text('Svi dani'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pon').last);
    await tester.pumpAndSettle();
    expect(find.text('Ukupno termina: 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reports loading errors', (tester) async {
    final service = FakeAnalyticsService()..fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppointmentAnalyticsScreen(service: service)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Greška mreže'), findsOneWidget);
    expect(find.text('Pokušaj ponovo'), findsOneWidget);
  });

  test('PDF and DOCX contain charts and filtered statistics', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const data = AppointmentAnalyticsSummary(
      department: 'Srce & zdravlje',
      period: '01.12.2026 - 08.12.2026',
      weekday: 'Pon',
      statuses: {'Zakazano': 1, 'Obavljeno': 0, 'Otkazano': 1, 'Ostalo': 0},
      days: [2, 0, 0, 0, 0, 0, 0],
      total: 2,
    );
    final png = await AppointmentAnalyticsExporter.chart(data);
    expect(png.take(4).toList(), [0x89, 0x50, 0x4e, 0x47]);
    final pdf = await AppointmentAnalyticsExporter.pdf(data);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    final docx = ZipDecoder().decodeBytes(
      await AppointmentAnalyticsExporter.docx(data),
    );
    expect(docx.findFile('word/media/chart.png'), isNotNull);
    final document = utf8.decode(
      docx.findFile('word/document.xml')!.content as List<int>,
    );
    expect(document, contains('Srce &amp; zdravlje'));
    expect(document, contains('Ukupno termina: 2'));
    expect(document, contains('<w:tbl>'));
    expect(document, contains('Otkazano'));
  });
}
