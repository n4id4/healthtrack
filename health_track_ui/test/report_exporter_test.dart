import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/utils/report_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final data = ReportData(
    patientName: 'Đorđe Šćepanović',
    periodLabel: 'Mjesec',
    generatedAt: DateTime(2026, 12, 6, 21, 0),
    sections: [
      ReportSection(
        title: 'Krvni pritisak',
        unit: 'mmHg',
        series: [
          ReportSeries('Sistolički', 0xFF1976D2, [
            ReportRow(DateTime(2026, 12, 1, 8), 120),
            ReportRow(DateTime(2026, 12, 2, 8), 128.5),
          ]),
          ReportSeries('Dijastolički', 0xFF40A3E8, [
            ReportRow(DateTime(2026, 12, 1, 8), 80),
            ReportRow(DateTime(2026, 12, 2, 8), 84),
          ]),
        ],
      ),
      const ReportSection(
        title: 'Težina',
        unit: 'kg',
        series: [ReportSeries('Težina', 0xFF3695C8, [])],
      ),
    ],
  );

  test('renderChart produces a PNG', () async {
    final png = await ReportExporter.renderChart(data.sections.first);
    expect(png, isNotNull);
    expect(png!.take(4).toList(), [0x89, 0x50, 0x4E, 0x47]);
    expect(await ReportExporter.renderChart(data.sections.last), isNull);
  });

  test('buildPdf generates a PDF document', () async {
    final bytes = await ReportExporter.buildPdf(data);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('buildDocx embeds the chart image', () async {
    final bytes = await ReportExporter.buildDocx(data);
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(archive.findFile('word/media/chart1.png'), isNotNull);
    expect(archive.findFile('word/_rels/document.xml.rels'), isNotNull);
    expect(archive.findFile('word/document.xml'), isNotNull);
  });
}
